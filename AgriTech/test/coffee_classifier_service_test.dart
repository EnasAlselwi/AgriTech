import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import 'package:agritech/core/config/app_state.dart';
import 'package:agritech/features/auth/data/auth_repository.dart';
import 'package:agritech/features/auth/data/auth_service.dart';
import 'package:agritech/features/auth/data/social_auth_provider_client.dart';
import 'package:agritech/models/agritech_models.dart';
import 'package:agritech/services/coffee_classifier_service.dart';
import 'package:agritech/services/network/api_client.dart';
import 'package:agritech/services/storage/secure_token_storage.dart';

class _StubClassifierService extends CoffeeClassifierService {
  _StubClassifierService(this.stubResult);

  final CoffeePredictionResult stubResult;
  int predictCalls = 0;

  @override
  Future<CoffeePredictionResult> predict(File imageFile) async {
    predictCalls++;
    return stubResult;
  }
}

class _FakeHttpAdapter implements HttpClientAdapter {
  _FakeHttpAdapter(this.handler);

  final Future<ResponseBody> Function(RequestOptions options) handler;
  final List<RequestOptions> requests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return handler(options);
  }

  @override
  void close({bool force = false}) {}
}

class _NoopSocialClient implements SocialIdentityClient {
  @override
  Future<String> signInWithFacebookAndGetIdToken() async => 'fb';

  @override
  Future<String> signInWithGoogleAndGetIdToken() async => 'google';

  @override
  Future<void> signOut() async {}
}

ResponseBody _jsonBody(Map<String, dynamic> data, {int statusCode = 200}) {
  return ResponseBody.fromString(
    jsonEncode(data),
    statusCode,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

img.Image _solidImage(int r, int g, int b, {int size = 224}) {
  final image = img.Image(width: size, height: size);
  for (int y = 0; y < size; y++) {
    for (int x = 0; x < size; x++) {
      image.setPixelRgb(x, y, r, g, b);
    }
  }
  return image;
}

img.Image _buildKeyboardImage() {
  final keyboard = img.Image(width: 224, height: 224);
  for (int y = 0; y < 224; y++) {
    for (int x = 0; x < 224; x++) {
      if ((x ~/ 16 + y ~/ 16).isEven) {
        keyboard.setPixelRgb(x, y, 36, 38, 42); // dark gray keycap (neutral)
      } else {
        keyboard.setPixelRgb(x, y, 30, 70, 210); // blue RGB backlight (H_cv > 100)
      }
    }
  }
  return keyboard;
}

img.Image _buildWhiteScreenImage() {
  final screen = img.Image(width: 224, height: 224);
  for (int y = 0; y < 224; y++) {
    for (int x = 0; x < 224; x++) {
      if (y < 24) {
        screen.setPixelRgb(x, y, 225, 228, 232); // light gray top bar
      } else {
        screen.setPixelRgb(x, y, 246, 247, 249); // white wall / screen
      }
    }
  }
  return screen;
}

img.Image _buildMostlyNeutralWithSmallPlantPatch() {
  // 85% neutral white/gray + 15% green patch -> plantRatio=0.15 (<0.20) & neutralRatio=0.85 (>0.60) -> REJECT
  final image = img.Image(width: 224, height: 224);
  for (int y = 0; y < 224; y++) {
    for (int x = 0; x < 224; x++) {
      if (y < 34) {
        image.setPixelRgb(x, y, 50, 140, 55); // ~15.2% green
      } else {
        image.setPixelRgb(x, y, 230, 230, 232); // ~84.8% neutral
      }
    }
  }
  return image;
}

void main() {
  group('CoffeeClassifierService — Foliage-Range HSV Pre-Filter & Gatekeeper Guards', () {
    test('Asset paths, HSV v2 foliage constants, and Gatekeeper v3.1 (0.35) threshold match spec', () {
      expect(
        CoffeeClassifierService.diseaseAsset,
        'assets/models/coffee_model_adapted_v6_2.tflite',
      );
      expect(
        CoffeeClassifierService.gatekeeperAsset,
        'assets/models/gatekeeper_leaf_filter_v3_1.tflite',
      );
      expect(
        CoffeeClassifierService.labelsAsset,
        'assets/models/labels.txt',
      );
      expect(CoffeeClassifierService.leafSanityMinHueCv, 0.0);
      expect(CoffeeClassifierService.leafSanityMaxHueCv, 100.0);
      expect(CoffeeClassifierService.leafSanityMinSaturation, 0.06);
      expect(CoffeeClassifierService.leafSanityMinValue, 0.05);
      expect(CoffeeClassifierService.minPlantRatio, 0.10);
      expect(CoffeeClassifierService.neutralComboMaxPlantRatio, 0.20);
      expect(CoffeeClassifierService.neutralComboMinNeutralRatio, 0.60);
      expect(CoffeeClassifierService.gatekeeperThreshold, 0.35);
    });

    test('Case 1: Yellow rust leaf (advanced orange/yellow) MUST NOT be rejected by HSV', () {
      // Advanced coffee leaf rust: orange-yellow lesions + chlorotic yellow (H_cv ~ 18..35)
      final yellowRust = img.Image(width: 224, height: 224);
      for (int y = 0; y < 224; y++) {
        for (int x = 0; x < 224; x++) {
          if ((x + y) % 3 == 0) {
            yellowRust.setPixelRgb(x, y, 215, 130, 20); // rust orange
          } else {
            yellowRust.setPixelRgb(x, y, 210, 185, 40); // chlorotic yellow
          }
        }
      }
      final metrics = computeLeafSanityMetrics(yellowRust);
      expect(metrics.plantRatio, greaterThan(0.70));
      expect(metrics.passedLeafSanity, isTrue);
    });

    test('Case 2: Brown Phoma leaf MUST NOT be rejected by HSV', () {
      // Necrotic dark brown + warm brown Phoma coffee leaf (H_cv ~ 10..20, V > 0.10, S > 0.15)
      final brownPhoma = img.Image(width: 224, height: 224);
      for (int y = 0; y < 224; y++) {
        for (int x = 0; x < 224; x++) {
          if ((x ~/ 8 + y ~/ 8).isEven) {
            brownPhoma.setPixelRgb(x, y, 115, 68, 35); // necrotic brown
          } else {
            brownPhoma.setPixelRgb(x, y, 95, 78, 38); // olive-brown border
          }
        }
      }
      final metrics = computeLeafSanityMetrics(brownPhoma);
      expect(metrics.plantRatio, greaterThan(0.70));
      expect(metrics.passedLeafSanity, isTrue);
    });

    test('Case 3: Healthy green coffee leaf passes HSV', () {
      final healthyLeaf = _solidImage(38, 112, 46);
      final metrics = computeLeafSanityMetrics(healthyLeaf);
      expect(metrics.plantRatio, greaterThan(0.95));
      expect(metrics.neutralRatio, lessThan(0.05));
      expect(metrics.passedLeafSanity, isTrue);
    });

    test('Case 4: Keyboard (dark gray + blue LEDs) rejected with plantRatio ~ 0', () {
      final metrics = computeLeafSanityMetrics(_buildKeyboardImage());
      expect(metrics.plantRatio, closeTo(0.0, 0.01));
      expect(metrics.passedLeafSanity, isFalse);
    });

    test('Case 5: White wall / screen & mostly-neutral clutter rejected by HSV', () {
      final screenMetrics = computeLeafSanityMetrics(_buildWhiteScreenImage());
      expect(screenMetrics.plantRatio, lessThan(0.10));
      expect(screenMetrics.neutralRatio, greaterThan(0.95));
      expect(screenMetrics.passedLeafSanity, isFalse);

      final comboMetrics = computeLeafSanityMetrics(
        _buildMostlyNeutralWithSmallPlantPatch(),
      );
      expect(comboMetrics.plantRatio, greaterThan(0.10));
      expect(comboMetrics.plantRatio, lessThan(0.20));
      expect(comboMetrics.neutralRatio, greaterThan(0.60));
      expect(comboMetrics.passedLeafSanity, isFalse);
    });

    test('Case 6: Hand, wood, and soil pass HSV v2 (delegated to Gatekeeper v3.1 @ 0.35)', () {
      final hand = _solidImage(212, 162, 130); // warm skin tone
      final wood = _solidImage(165, 108, 62); // warm wood grain
      final soil = _solidImage(118, 82, 54); // brown soil

      for (final sample in [hand, wood, soil]) {
        final metrics = computeLeafSanityMetrics(sample);
        expect(metrics.plantRatio, greaterThan(0.70));
        expect(metrics.passedLeafSanity, isTrue);
      }
    });

    test('predict() rejects keyboard & white screen at Stage 0 BEFORE Gatekeeper', () async {
      final tempDir = await Directory.systemTemp.createTemp('agritech_ood_');
      try {
        final keyboardFile = File('${tempDir.path}/keyboard_ood.png');
        await keyboardFile.writeAsBytes(img.encodePng(_buildKeyboardImage()));

        final whiteWallFile = File('${tempDir.path}/white_wall_ood.png');
        await whiteWallFile.writeAsBytes(img.encodePng(_buildWhiteScreenImage()));

        final service = CoffeeClassifierService();

        final kbResult = await service.predict(keyboardFile);
        expect(kbResult.status, 'Rejected');
        expect(kbResult.stage, 'Leaf_Sanity_Check_HSV');
        expect(kbResult.decision, 'Not_A_Leaf');
        expect(kbResult.isNotALeaf, isTrue);
        expect(kbResult.isRejectedByLeafSanity, isTrue);
        expect(kbResult.gatekeeperScore, 0.0);
        expect(kbResult.plantRatio, closeTo(0.0, 0.01));

        final wallResult = await service.predict(whiteWallFile);
        expect(wallResult.status, 'Rejected');
        expect(wallResult.stage, 'Leaf_Sanity_Check_HSV');
        expect(wallResult.decision, 'Not_A_Leaf');
        expect(wallResult.neutralRatio, greaterThan(0.95));
      } finally {
        await tempDir.delete(recursive: true);
      }
    });
  });

  group('AppState.runAndSyncDiagnosis — Laravel Save & Treatment Fetch', () {
    test('Accepted diagnosis saves to POST /diagnoses and hydrates Laravel treatments', () async {
      final storage = InMemoryTokenStorage();
      await storage.saveToken('7|farmer_token');

      final dio = Dio(BaseOptions(baseUrl: 'http://127.0.0.1:8000/api/v1'));
      final adapter = _FakeHttpAdapter((options) async {
        if (options.path == '/auth/me') {
          return _jsonBody({
            'success': true,
            'data': {
              'user_id': 2,
              'username': 'farmer1',
              'first_name': 'أحمد',
              'last_name': 'الحرازي',
              'email': 'farmer@agritech.local',
              'role': 'farmer',
              'account_status': 'active',
              'farmer': {'farmer_id': 1, 'user_id': 2, 'full_name': 'أحمد الحرازي'},
            },
          });
        }
        if (options.method == 'POST' && options.path == '/diagnoses') {
          return _jsonBody({
            'success': true,
            'deduplicated': false,
            'data': {
              'case_id': 42,
              'farm_id': 1,
              'predicted_label': 'Fungal_Disease',
              'confidence_score': 0.94,
              'gatekeeper_score': 0.91,
              'model_version': CoffeeClassifierService.modelVersion,
              'detected_at': '2026-12-23 20:55:00',
              'verification_status': 'pending',
              'farm': {'farm_id': 1, 'farm_name': 'مزرعة حراز للبن'},
              'disease': {
                'disease_id': 1,
                'name_en': 'Fungal_Disease',
                'name_ar': 'أمراض فطرية (صدأ وتبقع الأوراق)',
                'scientific_name': 'Hemileia vastatrix / Cercospora',
                'description': 'إصابة فطرية تظهر كبقع صفراء أو بنية.',
                'treatments': [
                  {
                    'treatment_id': 1,
                    'treatment_name': 'رش وقائي بأكسيد النحاس الميكروني',
                    'treatment_type': 'chemical',
                  },
                ],
              },
            },
          }, statusCode: 201);
        }
        return _jsonBody({'success': true, 'data': []});
      });
      dio.httpClientAdapter = adapter;

      final apiClient = ApiClient(tokenStorage: storage, dio: dio);
      final authRepo = AuthRepository(
        authService: AuthService(apiClient: apiClient),
        tokenStorage: storage,
        socialIdentityClient: _NoopSocialClient(),
      );
      final stubClassifier = _StubClassifierService(
        const CoffeePredictionResult(
          status: 'Accepted',
          stage: 'Confirmed_Diagnosis',
          decision: 'Fungal_Disease',
          gatekeeperScore: 0.91,
          plantRatio: 0.88,
          neutralRatio: 0.04,
          confidence: 0.94,
          probabilities: {
            'Fungal_Disease': 0.94,
            'Healthy': 0.03,
            'Miner': 0.02,
            'Phoma': 0.01,
          },
          inferenceMs: 120,
        ),
      );

      final appState = AppState(
        apiClient: apiClient,
        authRepository: authRepo,
        tokenStorage: storage,
        socialIdentityClient: _NoopSocialClient(),
        classifierService: stubClassifier,
      );

      await appState.restoreSession();

      final farm = FarmModel(
        id: '1',
        name: 'مزرعة حراز للبن',
        location: 'صنعاء - حراز',
        regionSubtitle: 'مدرجات حراز',
        areaHectares: 2.5,
        cropType: 'بن حرازي',
        featureBadge: 'مزرعة موثقة',
        connectedSensors: 1,
        bannerAsset: 'lib/assets/images/farm_banner_1.png',
      );
      appState.setDiagnosisCapturedImage(
        originalPath: 'asset:lib/assets/images/sample_leaf_rust.png',
        preprocessedPath: 'asset:lib/assets/images/sample_leaf_rust.png',
        source: 'الكاميرا',
        confirmed: true,
      );

      final result = await appState.runAndSyncDiagnosis(farm: farm);
      expect(result.isAccepted, isTrue);
      expect(stubClassifier.predictCalls, 1);
      expect(
        adapter.requests.any((r) => r.method == 'POST' && r.path == '/diagnoses'),
        isTrue,
      );
      expect(appState.activeDiagnosisResult, isNotNull);
      expect(appState.activeDiagnosisResult!.isSynced, isTrue);
      expect(appState.activeDiagnosisResult!.treatments, hasLength(1));
      expect(
        appState.activeDiagnosisResult!.treatments.first.name,
        'رش وقائي بأكسيد النحاس الميكروني',
      );

      appState.dispose();
    });

    test('Rejected Not_A_Leaf diagnosis skips Laravel upload and keeps history clean', () async {
      final storage = InMemoryTokenStorage();
      final dio = Dio(BaseOptions(baseUrl: 'http://127.0.0.1:8000/api/v1'));
      final adapter = _FakeHttpAdapter((_) async => _jsonBody({'success': true, 'data': []}));
      dio.httpClientAdapter = adapter;

      final apiClient = ApiClient(tokenStorage: storage, dio: dio);
      final stubClassifier = _StubClassifierService(
        const CoffeePredictionResult(
          status: 'Rejected',
          stage: 'Leaf_Sanity_Check_HSV',
          decision: 'Not_A_Leaf',
          gatekeeperScore: 0.0,
          plantRatio: 0.01,
          neutralRatio: 0.96,
          confidence: 0.0,
          probabilities: {},
          inferenceMs: 12,
          message: 'Not a leaf',
        ),
      );

      final appState = AppState(
        apiClient: apiClient,
        tokenStorage: storage,
        socialIdentityClient: _NoopSocialClient(),
        classifierService: stubClassifier,
      );
      final initialHistoryLen = appState.diagnosisHistory.length;

      final farm = FarmModel(
        id: '1',
        name: 'مزرعة حراز للبن',
        location: 'صنعاء',
        regionSubtitle: 'حراز',
        areaHectares: 2.0,
        cropType: 'بن',
        featureBadge: 'موثقة',
        connectedSensors: 0,
        bannerAsset: 'lib/assets/images/farm_banner_1.png',
      );
      appState.setDiagnosisCapturedImage(
        originalPath: 'asset:lib/assets/images/sample_leaf_rust.png',
        source: 'الكاميرا',
        confirmed: true,
      );

      final result = await appState.runAndSyncDiagnosis(farm: farm);
      expect(result.isNotALeaf, isTrue);
      expect(adapter.requests, isEmpty);
      expect(appState.diagnosisHistory.length, initialHistoryLen);

      appState.dispose();
    });
  });
}

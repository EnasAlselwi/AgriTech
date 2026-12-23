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

void main() {
  group('CoffeeClassifierService — OOD Leaf Sanity & Threshold Guards', () {
    test('Asset paths and raised Gatekeeper threshold match integration spec', () {
      expect(
        CoffeeClassifierService.diseaseAsset,
        'assets/models/coffee_model_adapted_v5.tflite',
      );
      expect(
        CoffeeClassifierService.gatekeeperAsset,
        'assets/models/gatekeeper_leaf_filter.tflite',
      );
      expect(
        CoffeeClassifierService.labelsAsset,
        'assets/models/labels.txt',
      );
      expect(CoffeeClassifierService.minGreenRatio, 0.15);
      expect(
        CoffeeClassifierService.gatekeeperThreshold,
        inInclusiveRange(0.45, 0.50),
      );
      // Previously 31.17% keyboard image passed at 0.25; must now be blocked.
      expect(0.3117 < CoffeeClassifierService.gatekeeperThreshold, isTrue);
    });

    test('HSV green ratio passes healthy and diseased coffee leaf colors', () {
      // Healthy dark green coffee leaf (RGB ~ 38, 112, 46 -> H ~ 126° -> H_cv ~ 63)
      final healthyLeaf = _solidImage(38, 112, 46);
      expect(
        computeLeafGreenRatio(healthyLeaf),
        greaterThanOrEqualTo(CoffeeClassifierService.minGreenRatio),
      );

      // Chlorotic yellow-green rust leaf (RGB ~ 135, 160, 45 -> H ~ 73° -> H_cv ~ 36.5)
      final chloroticLeaf = _solidImage(135, 160, 45);
      expect(
        computeLeafGreenRatio(chloroticLeaf),
        greaterThanOrEqualTo(CoffeeClassifierService.minGreenRatio),
      );
    });

    test('HSV green ratio rejects keyboard/electronics, wood/skin, and white surfaces', () {
      // Dark gray keyboard body with blue RGB keys
      final keyboard = img.Image(width: 224, height: 224);
      for (int y = 0; y < 224; y++) {
        for (int x = 0; x < 224; x++) {
          if ((x ~/ 16 + y ~/ 16).isEven) {
            keyboard.setPixelRgb(x, y, 36, 38, 42); // dark keycap
          } else {
            keyboard.setPixelRgb(x, y, 30, 70, 210); // blue LED backlight
          }
        }
      }
      expect(
        computeLeafGreenRatio(keyboard),
        lessThan(CoffeeClassifierService.minGreenRatio),
      );

      // Warm wooden desk / skin tone (orange-brown)
      final woodDesk = _solidImage(185, 115, 65);
      expect(
        computeLeafGreenRatio(woodDesk),
        lessThan(CoffeeClassifierService.minGreenRatio),
      );

      // White / silver electronics chassis
      final silverLaptop = _solidImage(215, 218, 220);
      expect(
        computeLeafGreenRatio(silverLaptop),
        lessThan(CoffeeClassifierService.minGreenRatio),
      );
    });

    test('predict() rejects non-leaf keyboard image at Stage 0 BEFORE Gatekeeper', () async {
      final tempDir = await Directory.systemTemp.createTemp('agritech_ood_');
      try {
        final keyboardFile = File('${tempDir.path}/keyboard_ood.png');
        final keyboardImg = _solidImage(40, 42, 46, size: 128);
        await keyboardFile.writeAsBytes(img.encodePng(keyboardImg));

        final service = CoffeeClassifierService();
        final result = await service.predict(keyboardFile);

        expect(result.status, 'Rejected');
        expect(result.stage, 'Leaf_Sanity_Check_HSV');
        expect(result.decision, 'Not_A_Leaf');
        expect(result.isNotALeaf, isTrue);
        expect(result.isRejectedByLeafSanity, isTrue);
        expect(result.gatekeeperScore, 0.0);
        expect(result.greenRatio, isNotNull);
        expect(result.greenRatio!, lessThan(0.15));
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
          greenRatio: 0.62,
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
          greenRatio: 0.01,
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

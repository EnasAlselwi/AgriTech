import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'package:tflite_flutter/tflite_flutter.dart';

class CoffeePredictionResult {
  const CoffeePredictionResult({
    required this.status,
    required this.stage,
    required this.decision,
    required this.gatekeeperScore,
    required this.confidence,
    required this.probabilities,
    required this.inferenceMs,
    this.greenRatio,
    this.topCandidate,
    this.message,
    this.modelVersion = CoffeeClassifierService.modelVersion,
  });

  final String status;
  final String stage;
  final String decision;
  final double gatekeeperScore;
  final double? greenRatio;
  final double confidence;
  final Map<String, double> probabilities;
  final int inferenceMs;
  final String? topCandidate;
  final String? message;
  final String modelVersion;

  bool get isAccepted => status == 'Accepted';
  bool get isNotALeaf => decision == 'Not_A_Leaf';
  bool get isUncertain => decision == 'Uncertain';
  bool get isRejectedByLeafSanity => stage == 'Leaf_Sanity_Check_HSV';
  bool get isRejectedByGatekeeper => stage == 'Gatekeeper_OOD_Filter';
}

/// Output of the single background isolate pass: deterministic HSV leaf sanity
/// check + (only if leaf sanity passes) the 5x TTA MobileNetV2 input tensors.
class _PreprocessResult {
  const _PreprocessResult({
    required this.greenRatio,
    required this.passedLeafSanity,
    required this.ttaTensors,
  });

  final double greenRatio;
  final bool passedLeafSanity;
  final List<Float32List> ttaTensors;
}

/// Computes deterministic foliage green ratio on an image resized to 224x224.
///
/// Uses the OpenCV HSV Hue scale (`H_cv = H_deg / 2` in `[0, 180)`):
/// - `H_cv` in `[25, 100]` (`50°..200°`: yellow-green through coffee leaf green to teal-green)
/// - `S > 0.20` (20%)
/// - `V > 0.20` (20%)
double computeLeafGreenRatio(img.Image squareCrop) {
  final resized = (squareCrop.width == 224 && squareCrop.height == 224)
      ? squareCrop
      : img.copyResize(
          squareCrop,
          width: 224,
          height: 224,
          interpolation: img.Interpolation.linear,
        );

  const int totalPixels = 224 * 224;
  int greenPixels = 0;

  for (int y = 0; y < 224; y++) {
    for (int x = 0; x < 224; x++) {
      final pixel = resized.getPixel(x, y);
      final double r = pixel.rNormalized.toDouble();
      final double g = pixel.gNormalized.toDouble();
      final double b = pixel.bNormalized.toDouble();

      final double maxVal = math.max(r, math.max(g, b));
      final double minVal = math.min(r, math.min(g, b));
      final double delta = maxVal - minVal;

      // Value (V > 20%)
      if (maxVal <= CoffeeClassifierService.leafSanityMinValue) {
        continue;
      }

      // Saturation (S > 20%)
      final double saturation = delta / maxVal;
      if (saturation <= CoffeeClassifierService.leafSanityMinSaturation) {
        continue;
      }

      // Hue in degrees [0, 360)
      double hueDeg;
      if (delta == 0.0) {
        hueDeg = 0.0;
      } else if (maxVal == r) {
        hueDeg = 60.0 * (((g - b) / delta) % 6.0);
      } else if (maxVal == g) {
        hueDeg = 60.0 * (((b - r) / delta) + 2.0);
      } else {
        hueDeg = 60.0 * (((r - g) / delta) + 4.0);
      }
      if (hueDeg < 0.0) {
        hueDeg += 360.0;
      }

      // OpenCV HSV hue scale [0, 180): H in [25, 100] == 50°..200°
      final double hueCv = hueDeg * 0.5;
      if (hueCv >= CoffeeClassifierService.leafSanityMinHueCv &&
          hueCv <= CoffeeClassifierService.leafSanityMaxHueCv) {
        greenPixels++;
      }
    }
  }

  return greenPixels / totalPixels;
}

/// Top-level function for background isolate Stage 0 (HSV Leaf Sanity Check)
/// followed by 5x TTA tensor encoding only when leaf sanity passes.
_PreprocessResult _preprocessAndCheckLeafIsolate(String imagePath) {
  final bytes = File(imagePath).readAsBytesSync();
  final rawDecoded = img.decodeImage(bytes);
  if (rawDecoded == null) {
    throw ArgumentError('تعذر فك ترميز ملف الصورة المحدد.');
  }

  final decoded = img.bakeOrientation(rawDecoded);
  final int minDim = decoded.width < decoded.height
      ? decoded.width
      : decoded.height;
  final cropped = img.copyCrop(
    decoded,
    x: (decoded.width - minDim) ~/ 2,
    y: (decoded.height - minDim) ~/ 2,
    width: minDim,
    height: minDim,
  );

  // Stage 0: Deterministic HSV Leaf Sanity Check (before Gatekeeper & 5x TTA)
  final resizedBase = img.copyResize(
    cropped,
    width: 224,
    height: 224,
    interpolation: img.Interpolation.linear,
  );
  final double greenRatio = computeLeafGreenRatio(resizedBase);
  if (greenRatio < CoffeeClassifierService.minGreenRatio) {
    return _PreprocessResult(
      greenRatio: greenRatio,
      passedLeafSanity: false,
      ttaTensors: const [],
    );
  }

  final rotatedExpanded = img.copyRotate(
    cropped,
    angle: 10,
    interpolation: img.Interpolation.linear,
  );
  final rotated = img.copyCrop(
    rotatedExpanded,
    x: (rotatedExpanded.width - minDim) ~/ 2,
    y: (rotatedExpanded.height - minDim) ~/ 2,
    width: minDim,
    height: minDim,
  );

  final int crop90Dim = (minDim * 0.90).round().clamp(1, minDim).toInt();
  final int crop90Offset = (minDim - crop90Dim) ~/ 2;
  final centerCrop90 = img.copyCrop(
    cropped,
    x: crop90Offset,
    y: crop90Offset,
    width: crop90Dim,
    height: crop90Dim,
  );

  Float32List encode(img.Image resized224) {
    final buffer = Float32List(1 * 224 * 224 * 3);
    int index = 0;
    for (int y = 0; y < 224; y++) {
      for (int x = 0; x < 224; x++) {
        final pixel = resized224.getPixel(x, y);
        buffer[index++] = (pixel.rNormalized * 2.0) - 1.0;
        buffer[index++] = (pixel.gNormalized * 2.0) - 1.0;
        buffer[index++] = (pixel.bNormalized * 2.0) - 1.0;
      }
    }
    return buffer;
  }

  Float32List resizeAndEncode(img.Image squareCrop) {
    final resized = img.copyResize(
      squareCrop,
      width: 224,
      height: 224,
      interpolation: img.Interpolation.linear,
    );
    return encode(resized);
  }

  return _PreprocessResult(
    greenRatio: greenRatio,
    passedLeafSanity: true,
    ttaTensors: [
      encode(resizedBase),
      resizeAndEncode(img.flipHorizontal(cropped.clone())),
      resizeAndEncode(img.flipVertical(cropped.clone())),
      resizeAndEncode(rotated),
      resizeAndEncode(centerCrop90),
    ],
  );
}

/// On-device three-stage coffee leaf disease classifier:
/// - Stage 0: Deterministic HSV Leaf Sanity Check (`greenRatio >= 0.15`)
/// - Stage 1: Gatekeeper OOD Leaf Filter (`gatekeeperScore >= 0.48`)
/// - Stage 2: 4-Class Disease Classifier v5 with 5x TTA (`confidence >= 0.85`)
class CoffeeClassifierService {
  Interpreter? _gatekeeperInterpreter;
  Interpreter? _diseaseInterpreter;
  IsolateInterpreter? _gatekeeperIsolate;
  IsolateInterpreter? _diseaseIsolate;
  List<String> _loadedLabels = classNames;

  static const String modelVersion = 'coffee_model_adapted_v5+gk_v1_hsv_tta5';
  static const String gatekeeperAsset =
      'assets/models/gatekeeper_leaf_filter.tflite';
  static const String diseaseAsset =
      'assets/models/coffee_model_adapted_v5.tflite';
  static const String labelsAsset = 'assets/models/labels.txt';

  // Stage 0: Deterministic HSV Leaf Sanity Check thresholds
  static const double leafSanityMinHueCv = 25.0; // OpenCV H [0..180] == 50°
  static const double leafSanityMaxHueCv = 100.0; // OpenCV H [0..180] == 200°
  static const double leafSanityMinSaturation = 0.20; // S > 20%
  static const double leafSanityMinValue = 0.20; // V > 20%
  static const double minGreenRatio = 0.15; // Reject Not_A_Leaf if < 15%

  // Stage 1: Gatekeeper OOD threshold temporarily raised from 0.25 -> 0.48
  // (within 0.45-0.50) to block keyboard/electronics OOD false positives.
  static const double gatekeeperThreshold = 0.48;

  // Stage 2: Safety-First disease classification threshold (5x TTA average)
  static const double diseaseThreshold = 0.85;

  static const List<String> classNames = [
    'Fungal_Disease',
    'Healthy',
    'Miner',
    'Phoma',
  ];

  List<String> get labels => List<String>.unmodifiable(_loadedLabels);

  Future<void> loadModels() async {
    if (_loadedLabels == classNames) {
      try {
        final rawLabels = await rootBundle.loadString(labelsAsset);
        final parsed = rawLabels
            .split(RegExp(r'\r?\n'))
            .map((line) => line.trim())
            .where((line) => line.isNotEmpty)
            .toList(growable: false);
        if (parsed.length == classNames.length) {
          _loadedLabels = parsed;
        }
      } catch (_) {
        _loadedLabels = classNames;
      }
    }

    if (_gatekeeperInterpreter == null) {
      final gk = await Interpreter.fromAsset(gatekeeperAsset);
      _gatekeeperInterpreter = gk;
      _gatekeeperIsolate = await IsolateInterpreter.create(address: gk.address);
    }
    if (_diseaseInterpreter == null) {
      final ds = await Interpreter.fromAsset(diseaseAsset);
      _diseaseInterpreter = ds;
      _diseaseIsolate = await IsolateInterpreter.create(address: ds.address);
    }
  }

  /// Evaluates only Stage 0 (HSV Leaf Sanity Check) on an image file without
  /// loading TFLite interpreters. Useful for fast OOD pre-validation & testing.
  Future<({double greenRatio, bool isLikelyLeaf})> evaluateLeafSanity(
    File imageFile,
  ) async {
    final prep = await compute(_preprocessAndCheckLeafIsolate, imageFile.path);
    return (greenRatio: prep.greenRatio, isLikelyLeaf: prep.passedLeafSanity);
  }

  Future<CoffeePredictionResult> predict(File imageFile) async {
    final sw = Stopwatch()..start();

    // Stage 0: Deterministic HSV Leaf Sanity Check BEFORE Gatekeeper
    final prep = await compute(_preprocessAndCheckLeafIsolate, imageFile.path);
    if (!prep.passedLeafSanity) {
      sw.stop();
      return CoffeePredictionResult(
        status: 'Rejected',
        stage: 'Leaf_Sanity_Check_HSV',
        decision: 'Not_A_Leaf',
        gatekeeperScore: 0.0,
        greenRatio: prep.greenRatio,
        confidence: 0.0,
        probabilities: const {},
        inferenceMs: sw.elapsedMilliseconds,
        message:
            'الصورة لا تحتوي على ورقة نبات خضراء صالحة للفحص '
            '(نسبة اللون الأخضر ${(prep.greenRatio * 100).toStringAsFixed(1)}% أقل من الحد الأدنى 15%). '
            'يرجى توجيه الكاميرا مباشرة نحو ورقة البن.',
      );
    }

    await loadModels();

    final gkIso = _gatekeeperIsolate;
    final dsIso = _diseaseIsolate;
    if (gkIso == null || dsIso == null) {
      throw StateError('تعذر تهيئة نماذج التشخيص على الجهاز.');
    }

    final ttaTensors = prep.ttaTensors;
    final activeLabels = _loadedLabels;

    // Stage 1: Gatekeeper OOD Leaf Filter (threshold 0.48)
    final gatekeeperOutput = <List<double>>[
      <double>[0.0],
    ];
    await gkIso.run(
      ttaTensors[0].reshape<double>(<int>[1, 224, 224, 3]),
      gatekeeperOutput,
    );
    final double gatekeeperScore = gatekeeperOutput[0][0];

    if (gatekeeperScore < gatekeeperThreshold) {
      sw.stop();
      return CoffeePredictionResult(
        status: 'Rejected',
        stage: 'Gatekeeper_OOD_Filter',
        decision: 'Not_A_Leaf',
        gatekeeperScore: gatekeeperScore,
        greenRatio: prep.greenRatio,
        confidence: 0.0,
        probabilities: const {},
        inferenceMs: sw.elapsedMilliseconds,
        message:
            'الصورة الملتقطة لا تحتوي على ورقة بن صالحة '
            '(درجة التحقق ${(gatekeeperScore * 100).toStringAsFixed(1)}% أقل من ${(gatekeeperThreshold * 100).toStringAsFixed(0)}%).',
      );
    }

    // Stage 2: 4-Class Disease Classifier with 5x TTA
    final probabilities = List<double>.filled(activeLabels.length, 0.0);
    for (final tensorBuffer in ttaTensors) {
      final diseaseOutput = <List<double>>[
        List<double>.filled(activeLabels.length, 0.0),
      ];
      await dsIso.run(
        tensorBuffer.reshape<double>(<int>[1, 224, 224, 3]),
        diseaseOutput,
      );
      for (int i = 0; i < activeLabels.length; i++) {
        probabilities[i] += diseaseOutput[0][i];
      }
    }

    for (int i = 0; i < activeLabels.length; i++) {
      probabilities[i] /= ttaTensors.length;
    }

    int bestIndex = 0;
    double maxConfidence = probabilities[0];
    for (int i = 1; i < probabilities.length; i++) {
      if (probabilities[i] > maxConfidence) {
        maxConfidence = probabilities[i];
        bestIndex = i;
      }
    }

    final probMap = <String, double>{
      for (int i = 0; i < activeLabels.length; i++)
        activeLabels[i]: probabilities[i],
    };

    sw.stop();

    if (maxConfidence < diseaseThreshold) {
      return CoffeePredictionResult(
        status: 'Rejected',
        stage: 'Smart_Rejection_Threshold',
        decision: 'Uncertain',
        gatekeeperScore: gatekeeperScore,
        greenRatio: prep.greenRatio,
        topCandidate: activeLabels[bestIndex],
        confidence: maxConfidence,
        probabilities: probMap,
        inferenceMs: sw.elapsedMilliseconds,
        message:
            'التشخيص غير مؤكد بدقة كافية (${(maxConfidence * 100).toStringAsFixed(0)}%). يرجى إعادة التصوير بإضاءة أوضح.',
      );
    }

    return CoffeePredictionResult(
      status: 'Accepted',
      stage: 'Confirmed_Diagnosis',
      decision: activeLabels[bestIndex],
      gatekeeperScore: gatekeeperScore,
      greenRatio: prep.greenRatio,
      confidence: maxConfidence,
      probabilities: probMap,
      inferenceMs: sw.elapsedMilliseconds,
    );
  }

  Future<void> dispose() async {
    await _gatekeeperIsolate?.close();
    await _diseaseIsolate?.close();
    _gatekeeperInterpreter?.close();
    _diseaseInterpreter?.close();
    _gatekeeperIsolate = null;
    _diseaseIsolate = null;
    _gatekeeperInterpreter = null;
    _diseaseInterpreter = null;
  }
}

import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'package:tflite_flutter/tflite_flutter.dart';

import '../../core/localization/app_strings.dart';

class LeafSanityMetrics {
  const LeafSanityMetrics({
    required this.plantRatio,
    required this.neutralRatio,
    required this.passedLeafSanity,
  });

  final double plantRatio;
  final double neutralRatio;
  final bool passedLeafSanity;
}

class CoffeePredictionResult {
  const CoffeePredictionResult({
    required this.status,
    required this.stage,
    required this.decision,
    required this.gatekeeperScore,
    required this.confidence,
    required this.probabilities,
    required this.inferenceMs,
    this.plantRatio,
    this.neutralRatio,
    this.topCandidate,
    this.message,
    this.modelVersion = CoffeeClassifierService.modelVersion,
  });

  final String status;
  final String stage;
  final String decision;
  final double gatekeeperScore;
  final double? plantRatio;
  final double? neutralRatio;
  final double confidence;
  final Map<String, double> probabilities;
  final int inferenceMs;
  final String? topCandidate;
  final String? message;
  final String modelVersion;

  /// Backwards-compatible alias for [plantRatio].
  double? get greenRatio => plantRatio;

  bool get isAccepted => status == 'Accepted';
  bool get isNotALeaf => decision == 'Not_A_Leaf';
  bool get isUncertain => decision == 'Uncertain';
  bool get isRejectedByLeafSanity => stage == 'Leaf_Sanity_Check_HSV';
  bool get isRejectedByGatekeeper => stage == 'Gatekeeper_OOD_Filter';
}

/// Output of the single background isolate pass: deterministic HSV foliage-range
/// sanity check + (only if leaf sanity passes) the 4x TTA MobileNetV2 tensors.
class _PreprocessResult {
  const _PreprocessResult({
    required this.sanity,
    required this.ttaTensors,
  });

  final LeafSanityMetrics sanity;
  final List<Float32List> ttaTensors;
}

/// Evaluates whether [plantRatio] and [neutralRatio] pass the foliage-range
/// HSV pre-filter.
///
/// Rejects as `Not_A_Leaf` ONLY when:
/// - `plantRatio < 0.10` (almost no plant-range color), OR
/// - `plantRatio < 0.20 && neutralRatio > 0.60` (mostly neutral + little foliage).
bool evaluateLeafSanityRule({
  required double plantRatio,
  required double neutralRatio,
}) {
  if (plantRatio < CoffeeClassifierService.minPlantRatio) {
    return false;
  }
  if (plantRatio < CoffeeClassifierService.neutralComboMaxPlantRatio &&
      neutralRatio > CoffeeClassifierService.neutralComboMinNeutralRatio) {
    return false;
  }
  return true;
}

/// Separable antialiased bilinear resize matching `PIL.Image.resize(..., Image.BILINEAR)`.
///
/// Unlike `package:image`'s `Interpolation.linear` (4-point un-antialiased sampling),
/// Pillow scales the triangle kernel support by `max(1.0, srcSize / dstSize)` when
/// downsampling, avoiding aliasing artifacts on high-resolution leaf photos.
img.Image resizeBilinearAntialiased(img.Image src, int dstWidth, int dstHeight) {
  final int srcWidth = src.width;
  final int srcHeight = src.height;
  if (srcWidth == dstWidth && srcHeight == dstHeight) {
    return src;
  }

  List<({int start, Float64List weights})> buildAxis(int inSize, int outSize) {
    final double scale = inSize / outSize;
    final double filterScale = scale < 1.0 ? 1.0 : scale;
    final double support = 1.0 * filterScale;
    final double invFilterScale = 1.0 / filterScale;

    return List<({int start, Float64List weights})>.generate(outSize, (i) {
      final double center = (i + 0.5) * scale;
      int xmin = (center - support + 0.5).floor();
      int xmax = (center + support + 0.5).floor();
      if (xmin < 0) xmin = 0;
      if (xmax > inSize) xmax = inSize;
      final int count = xmax - xmin;
      final weights = Float64List(count);
      double total = 0.0;
      for (int k = 0; k < count; k++) {
        final double x = ((xmin + k) - center + 0.5) * invFilterScale;
        final double absX = x.abs();
        final double w = absX < 1.0 ? (1.0 - absX) : 0.0;
        weights[k] = w;
        total += w;
      }
      if (total > 0.0) {
        final double invTotal = 1.0 / total;
        for (int k = 0; k < count; k++) {
          weights[k] *= invTotal;
        }
      }
      return (start: xmin, weights: weights);
    }, growable: false);
  }

  final xKernel = buildAxis(srcWidth, dstWidth);
  final yKernel = buildAxis(srcHeight, dstHeight);

  // Horizontal pass into floating-point RGB buffer
  final horiz = Float32List(dstWidth * srcHeight * 3);
  for (int y = 0; y < srcHeight; y++) {
    final int rowOut = y * dstWidth * 3;
    for (int x = 0; x < dstWidth; x++) {
      final entry = xKernel[x];
      final weights = entry.weights;
      final start = entry.start;
      double r = 0.0;
      double g = 0.0;
      double b = 0.0;
      for (int k = 0; k < weights.length; k++) {
        final w = weights[k];
        if (w == 0.0) continue;
        final px = src.getPixel(start + k, y);
        r += px.r.toDouble() * w;
        g += px.g.toDouble() * w;
        b += px.b.toDouble() * w;
      }
      final idx = rowOut + x * 3;
      horiz[idx] = r;
      horiz[idx + 1] = g;
      horiz[idx + 2] = b;
    }
  }

  // Vertical pass into uint8 RGB image
  final out = img.Image(width: dstWidth, height: dstHeight);
  for (int y = 0; y < dstHeight; y++) {
    final entry = yKernel[y];
    final weights = entry.weights;
    final start = entry.start;
    for (int x = 0; x < dstWidth; x++) {
      double r = 0.0;
      double g = 0.0;
      double b = 0.0;
      for (int k = 0; k < weights.length; k++) {
        final w = weights[k];
        if (w == 0.0) continue;
        final idx = ((start + k) * dstWidth + x) * 3;
        r += horiz[idx] * w;
        g += horiz[idx + 1] * w;
        b += horiz[idx + 2] * w;
      }
      out.setPixelRgb(
        x,
        y,
        r.round().clamp(0, 255),
        g.round().clamp(0, 255),
        b.round().clamp(0, 255),
      );
    }
  }
  return out;
}

/// Computes deterministic foliage-range HSV ratios on an image resized to 224x224.
///
/// Uses OpenCV-scale HSV (`H_cv = H_deg / 2` in `[0, 180)`, `S, V` in `[0, 1]`):
/// - Plant-like pixel: `H_cv` in `[0, 100]` (red-brown-orange-yellow-green),
///   `S > 0.06`, `V > 0.05` (HSV v2: covers sunlit glare & low-light leaves).
/// - Neutral pixel: `S < 0.06` (white / gray / black).
///
/// Yellowing rust and brown Phoma leaves fall inside `H_cv in [0, 100]` and pass;
/// gray/white/black/blue/violet/magenta non-plant images are rejected early.
LeafSanityMetrics computeLeafSanityMetrics(img.Image squareCrop) {
  final resized = (squareCrop.width == 224 && squareCrop.height == 224)
      ? squareCrop
      : resizeBilinearAntialiased(squareCrop, 224, 224);

  const int totalPixels = 224 * 224;
  int plantPixels = 0;
  int neutralPixels = 0;

  for (int y = 0; y < 224; y++) {
    for (int x = 0; x < 224; x++) {
      final pixel = resized.getPixel(x, y);
      final double r = pixel.rNormalized.toDouble();
      final double g = pixel.gNormalized.toDouble();
      final double b = pixel.bNormalized.toDouble();

      final double maxVal = math.max(r, math.max(g, b));
      final double minVal = math.min(r, math.min(g, b));
      final double delta = maxVal - minVal;

      final double v = maxVal;
      final double s = maxVal == 0.0 ? 0.0 : delta / maxVal;

      // Neutral pixels (white / gray / black): S < 0.06 (HSV v2)
      if (s < CoffeeClassifierService.leafSanityMinSaturation) {
        neutralPixels++;
        continue;
      }

      // Plant-like pixels require S > 0.06 and V > 0.05 (HSV v2)
      if (s <= CoffeeClassifierService.leafSanityMinSaturation ||
          v <= CoffeeClassifierService.leafSanityMinValue) {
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

      // OpenCV HSV hue scale [0, 180): H_cv in [0, 100] == 0°..200°
      final double hueCv = hueDeg * 0.5;
      if (hueCv >= CoffeeClassifierService.leafSanityMinHueCv &&
          hueCv <= CoffeeClassifierService.leafSanityMaxHueCv) {
        plantPixels++;
      }
    }
  }

  final double plantRatio = plantPixels / totalPixels;
  final double neutralRatio = neutralPixels / totalPixels;
  final bool passed = evaluateLeafSanityRule(
    plantRatio: plantRatio,
    neutralRatio: neutralRatio,
  );

  return LeafSanityMetrics(
    plantRatio: plantRatio,
    neutralRatio: neutralRatio,
    passedLeafSanity: passed,
  );
}

/// Top-level function for background isolate Stage 0 (HSV foliage-range check)
/// followed by trained-consistent 4x TTA tensor encoding only when leaf sanity passes.
///
/// 4x TTA variants (no V-Flip, no Rotate, no black corner padding):
/// 1) Original 1:1 center crop
/// 2) H-Flip (horizontal_flip=True in training)
/// 3) Center Crop 90% (~111% zoom, zoom_range=0.2 in training)
/// 4) Center Crop 90% + H-Flip
_PreprocessResult _preprocessAndCheckLeafIsolate(String imagePath) {
  final bytes = File(imagePath).readAsBytesSync();
  final rawDecoded = img.decodeImage(bytes);
  if (rawDecoded == null) {
    throw ArgumentError(AppStrings.tr('تعذر فك ترميز ملف الصورة المحدد.'));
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

  // Stage 0: Deterministic HSV Foliage-Range Sanity Check (before Gatekeeper & 4x TTA)
  final resizedBase = resizeBilinearAntialiased(cropped, 224, 224);
  final sanity = computeLeafSanityMetrics(resizedBase);
  if (!sanity.passedLeafSanity) {
    return _PreprocessResult(
      sanity: sanity,
      ttaTensors: const [],
    );
  }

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
    final resized = resizeBilinearAntialiased(squareCrop, 224, 224);
    return encode(resized);
  }

  return _PreprocessResult(
    sanity: sanity,
    ttaTensors: [
      encode(resizedBase),
      resizeAndEncode(img.flipHorizontal(cropped.clone())),
      resizeAndEncode(centerCrop90),
      resizeAndEncode(img.flipHorizontal(centerCrop90.clone())),
    ],
  );
}

/// On-device three-stage coffee leaf disease classifier:
/// - Stage 0: Deterministic HSV v2 Foliage-Range Pre-Filter
///   (`plantRatio >= 0.10` and not `(plantRatio < 0.20 && neutralRatio > 0.60)`)
/// - Stage 1: Gatekeeper v3.1 OOD Leaf Filter (`gatekeeperScore >= 0.35`)
/// - Stage 2: 4-Class Disease Classifier v6.2 with trained-consistent 4x TTA (`confidence >= 0.85`)
class CoffeeClassifierService {
  Interpreter? _gatekeeperInterpreter;
  Interpreter? _diseaseInterpreter;
  IsolateInterpreter? _gatekeeperIsolate;
  IsolateInterpreter? _diseaseIsolate;
  List<String> _loadedLabels = classNames;

  static const String modelVersion = 'coffee_model_adapted_v6_2+gk_v3_1_hsv2_tta4';
  static const int ttaVariantCount = 4;
  static const String gatekeeperAsset =
      'assets/models/gatekeeper_leaf_filter_v3_1.tflite';
  static const String diseaseAsset =
      'assets/models/coffee_model_adapted_v6_2.tflite';
  static const String labelsAsset = 'assets/models/labels.txt';

  // Stage 0: Deterministic HSV v2 Foliage-Range Pre-Filter thresholds
  static const double leafSanityMinHueCv = 0.0; // OpenCV H [0..180) == 0°
  static const double leafSanityMaxHueCv = 100.0; // OpenCV H [0..180) == 200°
  static const double leafSanityMinSaturation = 0.06; // HSV v2: S > 6% (S < 6% = neutral)
  static const double leafSanityMinValue = 0.05; // HSV v2: V > 5% (covers low-light leaves)
  static const double minPlantRatio = 0.10; // Reject if plantRatio < 10%
  static const double neutralComboMaxPlantRatio = 0.20; // Reject if < 20%...
  static const double neutralComboMinNeutralRatio = 0.60; // ...AND neutral > 60%

  // Stage 1: Gatekeeper v3.1 OOD threshold calibrated at 0.35
  static const double gatekeeperThreshold = 0.35;

  // Stage 2: Safety-First disease classification threshold (4x TTA raw softmax average)
  static const double diseaseThreshold = 0.85;

  static const List<String> classNames = [
    'Fungal_Disease',
    'Healthy',
    'Miner',
    'Phoma',
  ];

  List<String> get labels => List<String>.unmodifiable(_loadedLabels);

  static String _extractFilename(String path) {
    final normalized = path.replaceAll('\\', '/');
    final idx = normalized.lastIndexOf('/');
    return idx >= 0 ? normalized.substring(idx + 1) : normalized;
  }

  static void _logInferenceDebug({
    required String filename,
    required LeafSanityMetrics sanity,
    required double? gatekeeperScore,
    required Map<String, double> ttaProbs,
    required String decision,
    required String stage,
  }) {
    final gkStr = gatekeeperScore == null
        ? 'N/A'
        : gatekeeperScore.toStringAsFixed(4);
    final probsStr = ttaProbs.isEmpty
        ? '{}'
        : '{${ttaProbs.entries.map((e) => '${e.key}: ${e.value.toStringAsFixed(4)}').join(', ')}}';
    debugPrint(
      '[CoffeeClassifier] filename=$filename | '
      'plantRatio=${sanity.plantRatio.toStringAsFixed(4)} | '
      'neutralRatio=${sanity.neutralRatio.toStringAsFixed(4)} | '
      'gatekeeperScore=$gkStr | '
      'ttaProbs=$probsStr | '
      'decision=$decision ($stage)',
    );
  }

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

  /// Evaluates only Stage 0 (HSV foliage-range sanity check) on an image file
  /// without loading TFLite interpreters.
  Future<LeafSanityMetrics> evaluateLeafSanity(File imageFile) async {
    final prep = await compute(_preprocessAndCheckLeafIsolate, imageFile.path);
    return prep.sanity;
  }

  Future<CoffeePredictionResult> predict(File imageFile) async {
    final sw = Stopwatch()..start();
    final filename = _extractFilename(imageFile.path);

    // Stage 0: Deterministic HSV Foliage-Range Pre-Filter BEFORE Gatekeeper
    final prep = await compute(_preprocessAndCheckLeafIsolate, imageFile.path);
    final sanity = prep.sanity;
    if (!sanity.passedLeafSanity) {
      sw.stop();
      _logInferenceDebug(
        filename: filename,
        sanity: sanity,
        gatekeeperScore: null,
        ttaProbs: const {},
        decision: 'Not_A_Leaf',
        stage: 'Leaf_Sanity_Check_HSV',
      );
      return CoffeePredictionResult(
        status: 'Rejected',
        stage: 'Leaf_Sanity_Check_HSV',
        decision: 'Not_A_Leaf',
        gatekeeperScore: 0.0,
        plantRatio: sanity.plantRatio,
        neutralRatio: sanity.neutralRatio,
        confidence: 0.0,
        probabilities: const {},
        inferenceMs: sw.elapsedMilliseconds,
        message: AppStrings.tr(
          'الصورة لا تحتوي على ألوان نباتية كافية لورقة بن '
          '(نسبة الألوان النباتية ${(sanity.plantRatio * 100).toStringAsFixed(1)}%، '
          'نسبة المحايد ${(sanity.neutralRatio * 100).toStringAsFixed(1)}%). '
          'يرجى توجيه الكاميرا مباشرة نحو ورقة البن.',
        ),
      );
    }

    await loadModels();

    final gkIso = _gatekeeperIsolate;
    final dsIso = _diseaseIsolate;
    if (gkIso == null || dsIso == null) {
      throw StateError(AppStrings.tr('تعذر تهيئة نماذج التشخيص على الجهاز.'));
    }

    final ttaTensors = prep.ttaTensors;
    final activeLabels = _loadedLabels;

    // Stage 1: Gatekeeper v3.1 OOD Leaf Filter (threshold 0.35)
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
      _logInferenceDebug(
        filename: filename,
        sanity: sanity,
        gatekeeperScore: gatekeeperScore,
        ttaProbs: const {},
        decision: 'Not_A_Leaf',
        stage: 'Gatekeeper_OOD_Filter',
      );
      return CoffeePredictionResult(
        status: 'Rejected',
        stage: 'Gatekeeper_OOD_Filter',
        decision: 'Not_A_Leaf',
        gatekeeperScore: gatekeeperScore,
        plantRatio: sanity.plantRatio,
        neutralRatio: sanity.neutralRatio,
        confidence: 0.0,
        probabilities: const {},
        inferenceMs: sw.elapsedMilliseconds,
        message: AppStrings.tr(
          'الصورة الملتقطة لا تحتوي على ورقة بن صالحة '
          '(درجة التحقق ${(gatekeeperScore * 100).toStringAsFixed(1)}% أقل من ${(gatekeeperThreshold * 100).toStringAsFixed(0)}%).',
        ),
      );
    }

    // Stage 2: 4-Class Disease Classifier v6.2 with trained-consistent 4x TTA (raw softmax average)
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
      _logInferenceDebug(
        filename: filename,
        sanity: sanity,
        gatekeeperScore: gatekeeperScore,
        ttaProbs: probMap,
        decision: 'Uncertain',
        stage: 'Smart_Rejection_Threshold',
      );
      return CoffeePredictionResult(
        status: 'Rejected',
        stage: 'Smart_Rejection_Threshold',
        decision: 'Uncertain',
        gatekeeperScore: gatekeeperScore,
        plantRatio: sanity.plantRatio,
        neutralRatio: sanity.neutralRatio,
        topCandidate: activeLabels[bestIndex],
        confidence: maxConfidence,
        probabilities: probMap,
        inferenceMs: sw.elapsedMilliseconds,
        message: AppStrings.tr(
          'التشخيص غير مؤكد بدقة كافية (${(maxConfidence * 100).toStringAsFixed(0)}%). يرجى إعادة التصوير بإضاءة أوضح.',
        ),
      );
    }

    final finalDecision = activeLabels[bestIndex];
    _logInferenceDebug(
      filename: filename,
      sanity: sanity,
      gatekeeperScore: gatekeeperScore,
      ttaProbs: probMap,
      decision: finalDecision,
      stage: 'Confirmed_Diagnosis',
    );
    return CoffeePredictionResult(
      status: 'Accepted',
      stage: 'Confirmed_Diagnosis',
      decision: finalDecision,
      gatekeeperScore: gatekeeperScore,
      plantRatio: sanity.plantRatio,
      neutralRatio: sanity.neutralRatio,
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

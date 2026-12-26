import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:tflite_flutter/tflite_flutter.dart';
import '../../core/localization/app_strings.dart';

class CoffeePredictionResult {
  const CoffeePredictionResult({
    required this.status,
    required this.stage,
    required this.decision,
    required this.gatekeeperScore,
    required this.confidence,
    required this.probabilities,
    required this.inferenceMs,
    this.topCandidate,
    this.message,
    this.modelVersion = CoffeeClassifierService.modelVersion,
  });

  final String status;
  final String stage;
  final String decision;
  final double gatekeeperScore;
  final double confidence;
  final Map<String, double> probabilities;
  final int inferenceMs;
  final String? topCandidate;
  final String? message;
  final String modelVersion;

  bool get isAccepted => status == 'Accepted';
  bool get isNotALeaf => decision == 'Not_A_Leaf';
  bool get isUncertain => decision == 'Uncertain';
}

/// Top-level function for background isolate preprocessing (5x TTA).
List<Float32List> _buildTtaTensorsIsolate(String imagePath) {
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

  Float32List encode(img.Image squareCrop) {
    final resized = img.copyResize(
      squareCrop,
      width: 224,
      height: 224,
      interpolation: img.Interpolation.linear,
    );
    final buffer = Float32List(1 * 224 * 224 * 3);
    int index = 0;
    for (int y = 0; y < 224; y++) {
      for (int x = 0; x < 224; x++) {
        final pixel = resized.getPixel(x, y);
        buffer[index++] = (pixel.rNormalized * 2.0) - 1.0;
        buffer[index++] = (pixel.gNormalized * 2.0) - 1.0;
        buffer[index++] = (pixel.bNormalized * 2.0) - 1.0;
      }
    }
    return buffer;
  }

  return [
    encode(cropped),
    encode(img.flipHorizontal(cropped.clone())),
    encode(img.flipVertical(cropped.clone())),
    encode(rotated),
    encode(centerCrop90),
  ];
}

/// On-device two-stage coffee leaf disease classifier (Gatekeeper + v5 5x TTA).
class CoffeeClassifierService {
  Interpreter? _gatekeeperInterpreter;
  Interpreter? _diseaseInterpreter;
  IsolateInterpreter? _gatekeeperIsolate;
  IsolateInterpreter? _diseaseIsolate;

  static const String modelVersion = 'coffee_model_adapted_v5+gk_v1_tta5';
  static const String gatekeeperAsset =
      'lib/assets/models/gatekeeper_leaf_filter.tflite';
  static const String diseaseAsset =
      'lib/assets/models/coffee_model_adapted_v5.tflite';

  static const double gatekeeperThreshold = 0.25;
  static const double diseaseThreshold = 0.85;

  static const List<String> classNames = [
    'Fungal_Disease',
    'Healthy',
    'Miner',
    'Phoma',
  ];

  Future<void> loadModels() async {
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

  Future<CoffeePredictionResult> predict(File imageFile) async {
    final sw = Stopwatch()..start();
    await loadModels();

    final gkIso = _gatekeeperIsolate;
    final dsIso = _diseaseIsolate;
    if (gkIso == null || dsIso == null) {
      throw StateError(AppStrings.tr('تعذر تهيئة نماذج التشخيص على الجهاز.'));
    }

    final ttaTensors = await compute(_buildTtaTensorsIsolate, imageFile.path);

    // Stage 1: Gatekeeper OOD Leaf Filter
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
        confidence: 0.0,
        probabilities: const {},
        inferenceMs: sw.elapsedMilliseconds,
        message: AppStrings.tr('الصورة الملتقطة لا تحتوي على ورقة بن صالحة.'),
      );
    }

    // Stage 2: 4-Class Disease Classifier with 5x TTA
    final probabilities = List<double>.filled(classNames.length, 0.0);
    for (final tensorBuffer in ttaTensors) {
      final diseaseOutput = <List<double>>[
        List<double>.filled(classNames.length, 0.0),
      ];
      await dsIso.run(
        tensorBuffer.reshape<double>(<int>[1, 224, 224, 3]),
        diseaseOutput,
      );
      for (int i = 0; i < classNames.length; i++) {
        probabilities[i] += diseaseOutput[0][i];
      }
    }

    for (int i = 0; i < classNames.length; i++) {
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
      for (int i = 0; i < classNames.length; i++) classNames[i]: probabilities[i],
    };

    sw.stop();

    if (maxConfidence < diseaseThreshold) {
      return CoffeePredictionResult(
        status: 'Rejected',
        stage: 'Smart_Rejection_Threshold',
        decision: 'Uncertain',
        gatekeeperScore: gatekeeperScore,
        topCandidate: classNames[bestIndex],
        confidence: maxConfidence,
        probabilities: probMap,
        inferenceMs: sw.elapsedMilliseconds,
        message:
            AppStrings.tr('التشخيص غير مؤكد بدقة كافية (${(maxConfidence * 100).toStringAsFixed(0)}%). يرجى إعادة التصوير بإضاءة أوضح.'),
      );
    }

    return CoffeePredictionResult(
      status: 'Accepted',
      stage: 'Confirmed_Diagnosis',
      decision: classNames[bestIndex],
      gatekeeperScore: gatekeeperScore,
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

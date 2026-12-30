import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import 'package:agritech/services/ai/coffee_classifier_service.dart';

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
        keyboard.setPixelRgb(x, y, 36, 38, 42);
      } else {
        keyboard.setPixelRgb(x, y, 30, 70, 210);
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
        screen.setPixelRgb(x, y, 225, 228, 232);
      } else {
        screen.setPixelRgb(x, y, 246, 247, 249);
      }
    }
  }
  return screen;
}

img.Image _buildMostlyNeutralWithSmallPlantPatch() {
  final image = img.Image(width: 224, height: 224);
  for (int y = 0; y < 224; y++) {
    for (int x = 0; x < 224; x++) {
      if (y < 34) {
        image.setPixelRgb(x, y, 50, 140, 55);
      } else {
        image.setPixelRgb(x, y, 230, 230, 232);
      }
    }
  }
  return image;
}

void main() {
  group('CoffeeClassifierService — v6.2 + GK v3.1 + HSV v2 Pre-Filter', () {
    test('Asset paths, HSV v2 foliage constants, and Gatekeeper v3.1 (0.35) match spec', () {
      expect(
        CoffeeClassifierService.diseaseAsset,
        'assets/models/coffee_model_adapted_v6_2.tflite',
      );
      expect(
        CoffeeClassifierService.gatekeeperAsset,
        'assets/models/gatekeeper_leaf_filter_v3_1.tflite',
      );
      expect(CoffeeClassifierService.labelsAsset, 'assets/models/labels.txt');
      expect(CoffeeClassifierService.leafSanityMinHueCv, 0.0);
      expect(CoffeeClassifierService.leafSanityMaxHueCv, 100.0);
      expect(CoffeeClassifierService.leafSanityMinSaturation, 0.06);
      expect(CoffeeClassifierService.leafSanityMinValue, 0.05);
      expect(CoffeeClassifierService.minPlantRatio, 0.10);
      expect(CoffeeClassifierService.neutralComboMaxPlantRatio, 0.20);
      expect(CoffeeClassifierService.neutralComboMinNeutralRatio, 0.60);
      expect(CoffeeClassifierService.gatekeeperThreshold, 0.35);
      expect(CoffeeClassifierService.diseaseThreshold, 0.85);
      expect(CoffeeClassifierService.ttaVariantCount, 4);
      expect(CoffeeClassifierService.classNames, [
        'Fungal_Disease',
        'Healthy',
        'Miner',
        'Phoma',
      ]);
    });

    test('Yellow rust leaf passes HSV v2', () {
      final yellowRust = img.Image(width: 224, height: 224);
      for (int y = 0; y < 224; y++) {
        for (int x = 0; x < 224; x++) {
          if ((x + y) % 3 == 0) {
            yellowRust.setPixelRgb(x, y, 215, 130, 20);
          } else {
            yellowRust.setPixelRgb(x, y, 210, 185, 40);
          }
        }
      }
      final metrics = computeLeafSanityMetrics(yellowRust);
      expect(metrics.plantRatio, greaterThan(0.70));
      expect(metrics.passedLeafSanity, isTrue);
    });

    test('Brown Phoma leaf passes HSV v2', () {
      final brownPhoma = img.Image(width: 224, height: 224);
      for (int y = 0; y < 224; y++) {
        for (int x = 0; x < 224; x++) {
          if ((x ~/ 8 + y ~/ 8).isEven) {
            brownPhoma.setPixelRgb(x, y, 115, 68, 35);
          } else {
            brownPhoma.setPixelRgb(x, y, 95, 78, 38);
          }
        }
      }
      final metrics = computeLeafSanityMetrics(brownPhoma);
      expect(metrics.plantRatio, greaterThan(0.70));
      expect(metrics.passedLeafSanity, isTrue);
    });

    test('Healthy green coffee leaf passes HSV v2', () {
      final metrics = computeLeafSanityMetrics(_solidImage(38, 112, 46));
      expect(metrics.plantRatio, greaterThan(0.95));
      expect(metrics.neutralRatio, lessThan(0.05));
      expect(metrics.passedLeafSanity, isTrue);
    });

    test('Keyboard and white screen / mostly-neutral clutter rejected by HSV v2', () {
      final kb = computeLeafSanityMetrics(_buildKeyboardImage());
      expect(kb.plantRatio, closeTo(0.0, 0.01));
      expect(kb.passedLeafSanity, isFalse);

      final screen = computeLeafSanityMetrics(_buildWhiteScreenImage());
      expect(screen.plantRatio, lessThan(0.10));
      expect(screen.neutralRatio, greaterThan(0.95));
      expect(screen.passedLeafSanity, isFalse);

      final combo = computeLeafSanityMetrics(_buildMostlyNeutralWithSmallPlantPatch());
      expect(combo.plantRatio, greaterThan(0.10));
      expect(combo.plantRatio, lessThan(0.20));
      expect(combo.neutralRatio, greaterThan(0.60));
      expect(combo.passedLeafSanity, isFalse);
    });

    test('predict() rejects keyboard & white screen at Stage 0 BEFORE Gatekeeper', () async {
      final tempDir = await Directory.systemTemp.createTemp('agritech_ood_');
      try {
        final kbFile = File('${tempDir.path}/keyboard_ood.png');
        await kbFile.writeAsBytes(img.encodePng(_buildKeyboardImage()));
        final wallFile = File('${tempDir.path}/white_wall_ood.png');
        await wallFile.writeAsBytes(img.encodePng(_buildWhiteScreenImage()));

        final service = CoffeeClassifierService();
        final kbRes = await service.predict(kbFile);
        expect(kbRes.status, 'Rejected');
        expect(kbRes.stage, 'Leaf_Sanity_Check_HSV');
        expect(kbRes.decision, 'Not_A_Leaf');
        expect(kbRes.isRejectedByLeafSanity, isTrue);

        final wallRes = await service.predict(wallFile);
        expect(wallRes.status, 'Rejected');
        expect(wallRes.stage, 'Leaf_Sanity_Check_HSV');
        expect(wallRes.decision, 'Not_A_Leaf');
      } finally {
        await tempDir.delete(recursive: true);
      }
    });

    test('resizeBilinearAntialiased downsamples smoothly (no 4-point aliasing)', () {
      // Alternating 1px black/white checkerboard (393x393 -> 224x224) averages near 128
      final checker = img.Image(width: 393, height: 393);
      for (int y = 0; y < 393; y++) {
        for (int x = 0; x < 393; x++) {
          final v = (x + y).isEven ? 0 : 255;
          checker.setPixelRgb(x, y, v, v, v);
        }
      }
      final resized = resizeBilinearAntialiased(checker, 224, 224);
      expect(resized.width, 224);
      expect(resized.height, 224);
      final center = resized.getPixel(112, 112);
      // Antialiased triangle kernel yields smooth mid-gray (naive 4-point jumps wildly)
      expect(center.r, inInclusiveRange(96, 160));
    });
  });
}

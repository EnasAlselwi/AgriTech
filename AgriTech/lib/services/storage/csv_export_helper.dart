import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

/// Saves a CSV file to the user-visible Android **Downloads** folder using
/// `MediaStore.Downloads` (zero permissions required on Android 10+).
/// Falls back to external/app documents storage on other platforms.
Future<String> saveCsvToUserDownloads({
  required String fileName,
  required String csvContent,
}) async {
  const channel = MethodChannel('com.agritech.agritech/diagnosis_media');
  if (Platform.isAndroid) {
    try {
      final savedLabel = await channel.invokeMethod<String>(
        'saveCsvToDownloads',
        {'fileName': fileName, 'content': csvContent},
      );
      if (savedLabel != null && savedLabel.isNotEmpty) {
        return savedLabel;
      }
    } catch (_) {
      // Fallback below if channel is unavailable (e.g., before full rebuild)
    }
  }

  final dir = await getExternalStorageDirectory() ??
      await getApplicationDocumentsDirectory();
  final file = File('${dir.path}/$fileName');
  await file.writeAsString(csvContent);
  return file.path;
}

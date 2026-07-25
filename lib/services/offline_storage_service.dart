import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:image/image.dart' as img;
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/inspection_model.dart';

class OfflineStorageService {
  static const String _draftKey = 'draft_inspection_v1';
  static const String _queueKey = 'offline_inspection_queue_v1';

  Timer? _debounceTimer;

  void scheduleAutosave(
    InspectionFormModel model, {
    VoidCallback? onSaveStarted,
    VoidCallback? onSaveCompleted,
  }) {
    _debounceTimer?.cancel();
    onSaveStarted?.call();
    _debounceTimer = Timer(const Duration(milliseconds: 1500), () async {
      await saveDraft(model);
      onSaveCompleted?.call();
    });
  }

  static Future<void> saveDraft(InspectionFormModel model) async {
    final prefs = await SharedPreferences.getInstance();
    model.lastSavedAt = DateTime.now().toIso8601String();
    await prefs.setString(_draftKey, model.toJsonString());
  }

  static Future<InspectionFormModel?> loadDraft() async {
    final prefs = await SharedPreferences.getInstance();
    final jsonStr = prefs.getString(_draftKey);
    if (jsonStr == null || jsonStr.isEmpty) return null;

    try {
      return InspectionFormModel.fromJsonString(jsonStr);
    } catch (e) {
      return null;
    }
  }

  static Future<void> clearDraft() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_draftKey);
  }

  static Future<void> enqueueOfflineSubmission(
    InspectionFormModel model,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    List<String> queue = prefs.getStringList(_queueKey) ?? [];
    model.isSynced = false;
    queue.add(model.toJsonString());
    await prefs.setStringList(_queueKey, queue);
  }

  static Future<int> getPendingQueueCount() async {
    final prefs = await SharedPreferences.getInstance();
    List<String> queue = prefs.getStringList(_queueKey) ?? [];
    return queue.length;
  }

  static Future<bool> isOnline() async {
    final connectivityResult = await Connectivity().checkConnectivity();
    return !connectivityResult.contains(ConnectivityResult.none);
  }

  static Future<int> syncOfflineQueue() async {
    bool online = await isOnline();
    if (!online) return 0;

    final prefs = await SharedPreferences.getInstance();
    List<String> queue = prefs.getStringList(_queueKey) ?? [];
    if (queue.isEmpty) return 0;

    int syncedCount = 0;
    List<String> remainingQueue = [];

    for (String itemStr in queue) {
      try {
        await Future.delayed(const Duration(milliseconds: 600));
        syncedCount++;
      } catch (e) {
        remainingQueue.add(itemStr);
      }
    }

    await prefs.setStringList(_queueKey, remainingQueue);
    return syncedCount;
  }

  static Future<PhotoMetadata> processAndSavePhoto({
    required String originalPath,
    required String categoryKey,
    required double latitude,
    required double longitude,
    required String surveyorName,
  }) async {
    final bytes = await File(originalPath).readAsBytes();

    img.Image? image = img.decodeImage(bytes);
    if (image == null) {
      throw Exception('Gagal membaca data gambar dari kamera.');
    }

    const maxDimension = 1280;
    if (image.width > maxDimension || image.height > maxDimension) {
      if (image.width > image.height) {
        image = img.copyResize(image, width: maxDimension);
      } else {
        image = img.copyResize(image, height: maxDimension);
      }
    }

    final now = DateTime.now();
    final formattedTime = DateFormat('yyyy-MM-dd HH:mm:ss').format(now);
    final watermarkText =
        'WAKTU: $formattedTime\nGPS: ${latitude.toStringAsFixed(6)}, ${longitude.toStringAsFixed(6)}\nSURVEYOR: $surveyorName | $categoryKey.toUpperCase()';

    img.fillRect(
      image,
      x1: 10,
      y1: image.height - 90,
      x2: image.width - 10,
      y2: image.height - 10,
      color: img.ColorRgba8(0, 0, 0, 180),
    );

    img.drawString(
      image,
      watermarkText,
      font: img.arial14,
      x: 20,
      y: image.height - 82,
      color: img.ColorRgba8(255, 255, 255, 255),
    );

    final compressedBytes = img.encodeJpg(image, quality: 75);

    final appDir = await getApplicationDocumentsDirectory();
    final fileName = 'insp_${categoryKey}_${now.millisecondsSinceEpoch}.jpg';
    final savedFile = File('${appDir.path}/$fileName');
    await savedFile.writeAsBytes(compressedBytes);

    image = null;

    return PhotoMetadata(
      categoryKey: categoryKey,
      path: savedFile.path,
      latitude: latitude,
      longitude: longitude,
      timestampIso: now.toIso8601String(),
      surveyorName: surveyorName,
    );
  }
}

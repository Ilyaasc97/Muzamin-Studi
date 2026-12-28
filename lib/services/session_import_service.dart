import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:easy_localization/easy_localization.dart';

import '../core/app_logger.dart';
import '../models/timing_entry.dart';

class SessionImportResult {
  const SessionImportResult({
    this.lessonId,
    this.audioUrl,
    required this.entries,
    required this.maxId,
  });

  final String? lessonId;
  final String? audioUrl;
  final List<TimingEntry> entries;
  final int maxId;
}

class SessionImportOutcome {
  const SessionImportOutcome({
    this.data,
    this.errorMessage,
  });

  final SessionImportResult? data;
  final String? errorMessage;

  bool get isSuccess => data != null;
}

/// خدمة مسؤولة عن قراءة وتحليل ملفات الاستيراد بصيغة JSON
class SessionImportService {
  static Future<SessionImportOutcome> importFromJsonFile(String filePath) async {
    try {
      final file = File(filePath);
      if (!await file.exists()) {
        return SessionImportOutcome(
          errorMessage: 'errors.file_not_found'.tr(namedArgs: {'path': filePath}),
        );
      }

      final content = await file.readAsString();
      final json = jsonDecode(content) as Map<String, dynamic>;

      final lessonId = json['lesson_id'] as String? ?? json['lessonId'] as String?;
      final audioUrl = json['audio_url'] as String? ?? json['audioUrl'] as String?;

      final rawList = (json['segments'] as List?) ?? (json['verses'] as List?);
      if (rawList == null || rawList.isEmpty) {
        return SessionImportOutcome(
          errorMessage: 'import.no_verses'.tr(),
        );
      }

      final entries = <TimingEntry>[];
      int maxId = 0;
      for (final item in rawList) {
        final entry = TimingEntry.fromJson(item as Map<String, dynamic>);
        entries.add(entry);
        maxId = math.max(maxId, entry.id);
      }

      return SessionImportOutcome(
        data: SessionImportResult(
          lessonId: lessonId,
          audioUrl: audioUrl,
          entries: entries,
          maxId: maxId,
        ),
      );
    } catch (error, stack) {
      AppLogger.instance.error('خطأ في استيراد الملف', error, stack);
      return SessionImportOutcome(
        errorMessage: '${'import.import_error'.tr()}: $error',
      );
    }
  }
}

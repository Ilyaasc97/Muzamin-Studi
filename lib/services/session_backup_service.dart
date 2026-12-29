import 'dart:convert';

import 'package:easy_localization/easy_localization.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

import '../core/app_logger.dart';
import '../models/preloaded_script_item.dart';
import '../models/timing_entry.dart';

class SessionBackupInfo {
  const SessionBackupInfo({
    this.sourceFilePath,
    required this.fileName,
    required this.segmentCount,
    this.savedAt,
  });

  final String? sourceFilePath;
  final String fileName;
  final int segmentCount;
  final DateTime? savedAt;
}

class SessionBackupData {
  const SessionBackupData({
    required this.entries,
    required this.nextVerse,
    required this.idCounter,
    this.activeType,
    this.activePage,
    this.preloadedScript,
    required this.scriptIndex,
    this.sourceFilePath,
    this.pendingStartMs,
    this.continuousMode = false,
  });

  final List<TimingEntry> entries;
  final int nextVerse;
  final int idCounter;
  final SegmentType? activeType;
  final int? activePage;
  final List<PreloadedScriptItem>? preloadedScript;
  final int scriptIndex;
  final String? sourceFilePath;
  final int? pendingStartMs;
  final bool continuousMode;
}

/// خدمة مسؤولة عن حفظ واسترجاع وحذف النسخة الاحتياطية للجلسة في SharedPreferences
class SessionBackupService {
  static const String _backupKey = 'session_backup';

  static Future<void> saveBackup({
    required List<TimingEntry> entries,
    required int nextVerse,
    required int idCounter,
    required SegmentType activeType,
    required int? activePage,
    required String? sourceFilePath,
    required List<PreloadedScriptItem> preloadedScript,
    required int scriptIndex,
    int? pendingStartMs,
    bool continuousMode = false,
  }) async {
    if (entries.isEmpty && pendingStartMs == null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final backup = <String, dynamic>{
        'entries': entries.map((e) => e.toJson()).toList(),
        'nextVerse': nextVerse,
        'idCounter': idCounter,
        'activeType': activeType.name,
        'activePage': activePage,
        'sourceFilePath': sourceFilePath,
        'preloadedScript': preloadedScript.map((e) => e.toJson()).toList(),
        'scriptIndex': scriptIndex,
        'pendingStartMs': pendingStartMs,
        'continuousMode': continuousMode,
        'savedAt': DateTime.now().toIso8601String(),
      };
      await prefs.setString(_backupKey, jsonEncode(backup));
    } catch (error, stack) {
      AppLogger.instance.warn('خطأ في الحفظ التلقائي', error, stack);
    }
  }

  static Future<SessionBackupInfo?> checkPreviousBackup() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final backup = prefs.getString(_backupKey);
      if (backup == null) return null;

      final data = jsonDecode(backup) as Map<String, dynamic>;
      final rawEntries = data['entries'] as List?;
      if (rawEntries == null || rawEntries.isEmpty) return null;

      final sourcePath = data['sourceFilePath'] as String?;
      final String fileName;
      if (sourcePath != null && sourcePath.isNotEmpty) {
        fileName = p.basename(sourcePath);
      } else {
        fileName = 'export.verses_ready'.tr();
      }

      DateTime? savedAt;
      if (data['savedAt'] is String) {
        savedAt = DateTime.tryParse(data['savedAt'] as String);
      }

      return SessionBackupInfo(
        sourceFilePath: sourcePath,
        fileName: fileName,
        segmentCount: rawEntries.length,
        savedAt: savedAt,
      );
    } catch (e, stack) {
      AppLogger.instance.warn('خطأ في فحص النسخة الاحتياطية', e, stack);
      return null;
    }
  }

  static Future<SessionBackupData?> loadBackupData() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final backup = prefs.getString(_backupKey);
      if (backup == null) return null;

      final data = jsonDecode(backup) as Map<String, dynamic>;
      final rawEntries = data['entries'] as List?;
      final loadedEntries = rawEntries
          ?.map((e) => TimingEntry.fromJson(e as Map<String, dynamic>))
          .toList();

      if (loadedEntries == null || loadedEntries.isEmpty) return null;

      SegmentType? activeType;
      if (data['activeType'] != null) {
        activeType = SegmentType.fromString(data['activeType'] as String?);
      }

      List<PreloadedScriptItem>? preloadedScript;
      if (data['preloadedScript'] is List) {
        preloadedScript = (data['preloadedScript'] as List)
            .map((e) => PreloadedScriptItem.fromJson(e))
            .toList();
      }

      return SessionBackupData(
        entries: loadedEntries,
        nextVerse: data['nextVerse'] as int? ?? loadedEntries.length + 1,
        idCounter: data['idCounter'] as int? ?? loadedEntries.length,
        activeType: activeType,
        activePage: data['activePage'] as int?,
        preloadedScript: preloadedScript,
        scriptIndex: data['scriptIndex'] as int? ?? 0,
        sourceFilePath: data['sourceFilePath'] as String?,
        pendingStartMs: data['pendingStartMs'] as int?,
        continuousMode: data['continuousMode'] as bool? ?? false,
      );
    } catch (error, stack) {
      AppLogger.instance.error('خطأ في استرجاع النسخة الاحتياطية', error, stack);
      return null;
    }
  }

  static Future<void> clearBackup() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_backupKey);
    } catch (error, stack) {
      AppLogger.instance.warn('خطأ في حذف النسخة الاحتياطية', error, stack);
    }
  }
}

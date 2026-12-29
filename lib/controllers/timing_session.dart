import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:easy_localization/easy_localization.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path/path.dart' as p;

import '../core/app_logger.dart';
import '../models/preloaded_script_item.dart';
import '../models/timing_entry.dart';
import '../services/audio_download_service.dart';
import '../services/quran_api_service.dart';
import '../services/quran_filename_parser.dart';
import '../services/quran_font_service.dart';
import '../services/session_backup_service.dart';
import '../services/session_import_service.dart';
import '../services/settings_service.dart';
import '../services/waveform_service.dart';

export '../services/session_backup_service.dart' show SessionBackupInfo;

class TimingSession extends ChangeNotifier {
  TimingSession({bool autoRestoreBackup = false}) {
    _latencyOffsetMs = SettingsService.instance.latencyOffsetMs;
    _initAutoSave();
    if (autoRestoreBackup) {
      restoreSessionFromBackup();
    }
  }

  Timer? _autoSaveTimer;
  Timer? _debounceSaveTimer;

  final AudioPlayer player = AudioPlayer();

  static const List<double> speeds = <double>[
    0.5,
    0.75,
    0.85,
    1.0,
    1.15,
    1.25,
    1.5,
    1.75,
    2.0
  ];

  static const List<String> supportedAudioExtensions = <String>[
    'mp3',
    'm4a',
    'aac',
    'wav',
    'ogg',
    'opus',
    'flac',
    'wma',
  ];

  static const List<XTypeGroup> audioTypeGroups = <XTypeGroup>[
    XTypeGroup(
      label: 'ملفات صوتية',
      extensions: supportedAudioExtensions,
    ),
  ];

  final List<TimingEntry> _entries = <TimingEntry>[];
  final List<_SessionSnapshot> _undoStack = <_SessionSnapshot>[];
  static const int _maxUndoHistory = 30;
  final List<PreloadedScriptItem> _preloadedScript = <PreloadedScriptItem>[];
  int _scriptIndex = 0;

  int _idCounter = 0;
  int _nextVerse = 1;
  int? _pendingStartMs;
  DateTime? _lastMarkTapAt;
  double _speed = 1.0;
  int _latencyOffsetMs = 0;
  SegmentType _activeType = SegmentType.quran;
  int? _activePage;
  String? _sourceFilePath;
  String? _lastError;
  bool _loading = false;
  String? _loadingLabel;
  double? _downloadProgress;

  final AudioDownloadService _downloadService = AudioDownloadService();

  int? _previewingEntryId;
  bool _previewLoop = false;
  StreamSubscription<Duration>? _previewSubscription;

  int? get previewingEntryId => _previewingEntryId;
  bool get isPreviewLoop => _previewLoop;

  String? _importedLessonId;
  String? _importedAudioUrl;

  List<TimingEntry> get entries => List<TimingEntry>.unmodifiable(_entries);
  bool get canUndo => _undoStack.isNotEmpty || _entries.isNotEmpty;

  /// معرفات المقاطع المتداخلة زمنياً أو غير الصالحة
  Set<int> get overlappingEntryIds {
    if (_entries.isEmpty) return const <int>{};
    final sorted = List<TimingEntry>.from(_entries)
      ..sort((a, b) {
        final cmp = a.startMs.compareTo(b.startMs);
        return cmp != 0 ? cmp : a.endMs.compareTo(b.endMs);
      });
    final ids = <int>{};
    for (int i = 0; i < sorted.length; i++) {
      final curr = sorted[i];
      if (!curr.isValid) {
        ids.add(curr.id);
      }
      if (i > 0) {
        final prev = sorted[i - 1];
        if (curr.startMs < prev.endMs) {
          ids.add(prev.id);
          ids.add(curr.id);
        }
      }
    }
    return ids;
  }

  bool get hasOverlaps => overlappingEntryIds.isNotEmpty;

  /// المقطع المسجل الموافق لموضع التشغيل الحالي أثناء المراجعة
  TimingEntry? entryAtPosition(int positionMs) {
    if (_previewingEntryId != null) {
      for (final e in _entries) {
        if (e.id == _previewingEntryId) return e;
      }
    }
    if (_entries.isEmpty) return null;
    for (final e in _entries) {
      if (positionMs >= e.startMs && positionMs < e.endMs) {
        return e;
      }
    }
    return null;
  }
  List<String> get preloadedScript =>
      List<String>.unmodifiable(_preloadedScript.map((e) => e.text));
  int get scriptIndex => _scriptIndex;
  bool get hasPreloadedScript =>
      _preloadedScript.isNotEmpty && _scriptIndex < _preloadedScript.length;
  bool get canPrevScriptLine => _preloadedScript.isNotEmpty && _scriptIndex > 0;
  bool get canSkipScriptLine => hasPreloadedScript;
  int get totalScriptCount => _preloadedScript.length;
  int get currentScriptVerseIndex => _scriptIndex + 1;
  PreloadedScriptItem? get currentScriptItem =>
      hasPreloadedScript ? _preloadedScript[_scriptIndex] : null;
  String? get currentScriptLine => currentScriptItem?.text;
  int? get currentScriptPage => currentScriptItem?.page ?? _activePage;
  String get currentScriptFontFamily =>
      currentScriptItem?.fontFamily ??
      QuranFontService.getFontFamilyForPage(currentScriptPage);
  int? get currentScriptVerseNumber => currentScriptItem?.verseNumber ?? _nextVerse;

  bool get hasPendingStart => _pendingStartMs != null;
  int? get pendingStartMs => _pendingStartMs;
  int get nextVerse => _nextVerse;
  double get speed => _speed;
  int get latencyOffsetMs => _latencyOffsetMs;
  SegmentType get activeType => _activeType;
  int? get activePage => _activePage;
  String? get sourceFilePath => _sourceFilePath;
  String? get lastError => _lastError;
  bool get loading => _loading;
  String? get loadingLabel => _loadingLabel;
  double? get downloadProgress => _downloadProgress;
  bool get hasSource => _sourceFilePath != null;
  String? get sourceFileName =>
      _sourceFilePath == null ? null : p.basename(_sourceFilePath!);
  String? get importedLessonId => _importedLessonId;
  String? get importedAudioUrl => _importedAudioUrl;

  void cancelLoading({bool notify = true}) {
    _downloadService.cancel();

    try {
      player.stop();
    } catch (_) {}

    _loading = false;
    _loadingLabel = null;
    _downloadProgress = null;
    _lastError = 'errors.download_cancelled'.tr();
    if (notify) {
      notifyListeners();
    }
  }

  void setActiveType(SegmentType type) {
    if (_activeType == type) return;
    _activeType = type;
    notifyListeners();
  }

  void setActivePage(int? page) {
    if (_activePage == page) return;
    _activePage = page;
    if (page != null) {
      QuranFontService.instance.ensurePageFontLoaded(page);
    }
    notifyListeners();
  }

  void incrementPage() {
    _activePage = (_activePage ?? 0) + 1;
    if (_activePage != null) {
      QuranFontService.instance.ensurePageFontLoaded(_activePage!);
    }
    notifyListeners();
  }

  void _syncCurrentScriptState() {
    if (hasPreloadedScript) {
      final item = _preloadedScript[_scriptIndex];
      if (item.page != null) {
        _activePage = item.page;
        QuranFontService.instance.ensurePageFontLoaded(item.page!);
      }
      if (item.verseNumber != null) {
        _nextVerse = item.verseNumber!;
      }
      if (item.segmentType != null) {
        _activeType = item.segmentType!;
      }
    }
  }

  void setPreloadedVerses(List<FetchedVerse> verses) {
    _preloadedScript.clear();
    for (final v in verses) {
      _preloadedScript.add(PreloadedScriptItem.fromFetchedVerse(v));
      if (v.page != null) {
        QuranFontService.instance.ensurePageFontLoaded(v.page!);
      }
    }
    _scriptIndex = 0;
    _syncCurrentScriptState();
    AppLogger.instance.info('تم تحميل ${_preloadedScript.length} آية للتلقيم التلقائي');
    notifyListeners();
  }

  void setPreloadedScript(List<String> lines) {
    _preloadedScript.clear();
    for (final line in lines) {
      final trimmed = line.trim();
      if (trimmed.isNotEmpty) {
        _preloadedScript.add(PreloadedScriptItem(text: trimmed));
      }
    }
    _scriptIndex = 0;
    _syncCurrentScriptState();
    AppLogger.instance.info('تم تحميل ${_preloadedScript.length} نصاً للتلقيم التلقائي');
    notifyListeners();
  }

  void clearPreloadedScript() {
    _preloadedScript.clear();
    _scriptIndex = 0;
    notifyListeners();
  }

  void prevScriptLine() {
    if (_scriptIndex > 0) {
      _scriptIndex--;
      _syncCurrentScriptState();
      notifyListeners();
    }
  }

  void skipScriptLine() {
    if (hasPreloadedScript) {
      _scriptIndex++;
      _syncCurrentScriptState();
      notifyListeners();
    }
  }

  Future<String?> pickAndLoadAudio({bool preserveEntries = false}) async {
    try {
      final initialDir = SettingsService.instance.effectiveAudioDir;
      final XFile? file = await openFile(
        acceptedTypeGroups: <XTypeGroup>[
          XTypeGroup(
            label: 'file.audio_files_filter'.tr(),
            extensions: supportedAudioExtensions,
          ),
        ],
        initialDirectory: initialDir,
      );
      if (file == null) return null;
      return await loadLocalFile(file.path, preserveEntries: preserveEntries);
    } catch (e, stack) {
      AppLogger.instance.error('خطأ في فتح الملف الصوتي', e, stack);
      return null;
    }
  }

  Future<String?> loadLocalFile(
    String path, {
    bool preserveEntries = false,
  }) async {
    if (!File(path).existsSync()) {
      _lastError = 'errors.file_not_found'.tr(namedArgs: {'path': path});
      notifyListeners();
      return null;
    }
    final String lessonId = generateLessonIdFromPath(path);
    try {
      final dir = p.dirname(path);
      if (dir.isNotEmpty && dir != '.') {
        unawaited(SettingsService.instance.setLastAudioDir(dir));
      }
    } catch (_) {}
    final ok = await _loadAudio(
      () => player.setFilePath(path),
      label: p.basename(path),
      filePath: path,
      preserveEntries: preserveEntries,
    );
    return ok ? lessonId : null;
  }

  Future<String?> loadRemoteUrl(
    String rawUrl, {
    bool preserveEntries = false,
  }) async {
    final String url = rawUrl.trim();
    final Uri? uri = Uri.tryParse(url);
    final bool valid =
        uri != null && (uri.scheme == 'http' || uri.scheme == 'https');
    if (!valid) {
      _lastError = 'errors.invalid_url'.tr();
      notifyListeners();
      return null;
    }

    final String name = p.basename(uri.path);
    final String label = name.isNotEmpty ? name : 'remote_audio.mp3';
    final String lessonId = generateLessonIdFromPath(name.isEmpty ? url : name);

    _downloadService.resetCancellation();
    _loading = true;
    _loadingLabel = label;
    _downloadProgress = null;
    _lastError = null;
    notifyListeners();

    try {
      final File tempFile = await _downloadService.downloadToCache(
        uri: uri,
        name: name,
        onProgress: (double progress) {
          if (_downloadProgress == null ||
              (progress - _downloadProgress!).abs() >= 0.02 ||
              progress >= 1.0) {
            _downloadProgress = progress;
            notifyListeners();
          }
        },
      );

      final ok = await _loadAudio(
        () => player.setFilePath(tempFile.path),
        label: label,
        filePath: tempFile.path,
        preserveEntries: preserveEntries,
      );

      return ok ? lessonId : null;
    } catch (error, stack) {
      if (_downloadService.isCancelled) {
        _lastError = 'errors.download_cancelled'.tr();
        AppLogger.instance.info('تم إلغاء تحميل الملف بواسطة المستخدم');
      } else {
        _lastError = '${'errors.load_failed'.tr()}: $error';
        AppLogger.instance.error('فشل تحميل الملف الصوتي من الرابط', error, stack);
      }
      return null;
    } finally {
      _loading = false;
      _loadingLabel = null;
      _downloadProgress = null;
      notifyListeners();
    }
  }

  static String generateLessonIdFromPath(String path) {
    final String filename = p.basenameWithoutExtension(path);
    return filename
        .replaceAll(RegExp(r'[<>:"/\\|?*\s]+'), '_')
        .replaceAll(RegExp(r'_+'), '_')
        .replaceAll(RegExp(r'^_|_$'), '');
  }

  Future<bool> _loadAudio(
    Future<Duration?> Function() load, {
    required String label,
    String? filePath,
    bool preserveEntries = false,
  }) async {
    _loading = true;
    _loadingLabel = label;
    _lastError = null;
    notifyListeners();
    try {
      await load().timeout(
        const Duration(seconds: 25),
        onTimeout: () {
          throw TimeoutException('errors.timeout'.tr());
        },
      );
      if (_downloadService.isCancelled) {
        throw Exception('Audio loading cancelled by user');
      }
      _sourceFilePath = filePath ?? label;
      if (!preserveEntries) {
        _resetEntries();
      }
      if (filePath != null) {
        await WaveformService.instance.generateFromFile(filePath);
      } else {
        await WaveformService.instance.generateFallback();
      }
      if (preserveEntries && (_entries.isNotEmpty || _pendingStartMs != null)) {
        final resumeMs = _pendingStartMs ?? _entries.last.endMs;
        if (resumeMs > 0) {
          final dur = player.duration;
          final clampedMs = (dur != null && dur > Duration.zero)
              ? resumeMs.clamp(0, dur.inMilliseconds)
              : resumeMs;
          await player.seek(Duration(milliseconds: clampedMs));
        }
      }
      if (!preserveEntries && _preloadedScript.isEmpty) {
        await _tryAutoFetchVersesFromFilename(label);
      }
      AppLogger.instance.info('تم تحميل الملف الصوتي بنجاح: $label');
      return true;
    } catch (error, stack) {
      if (_downloadService.isCancelled) {
        _lastError = 'errors.download_cancelled'.tr();
      } else {
        _lastError = '${'errors.load_failed'.tr()}: $error';
      }
      AppLogger.instance.error('فشل تحميل الملف الصوتي', error, stack);
      return false;
    } finally {
      _loading = false;
      _loadingLabel = null;
      notifyListeners();
    }
  }

  Future<void> _tryAutoFetchVersesFromFilename(String label) async {
    try {
      final parsed = QuranFilenameParser.parse(label);
      if (parsed == null ||
          parsed.fromVerse == null ||
          parsed.toVerse == null) {
        return;
      }
      final verses = await QuranApiService.instance.fetchVersesByRange(
        fromSurahNumber: parsed.surah.number,
        fromVerse: parsed.fromVerse!,
        toSurahNumber: parsed.surah.number,
        toVerse: parsed.toVerse!,
      );
      if (verses.isNotEmpty) {
        setPreloadedVerses(verses);
      }
    } catch (e, stack) {
      AppLogger.instance.warn('تعذر الجلب التلقائي للآيات من اسم الملف', e, stack);
    }
  }

  void togglePreviewLoop() {
    _previewLoop = !_previewLoop;
    notifyListeners();
  }

  void stopPreview() {
    _previewSubscription?.cancel();
    _previewSubscription = null;
    _previewingEntryId = null;
    notifyListeners();
  }

  Future<void> playEntryPreview(TimingEntry entry) async {
    if (_sourceFilePath == null) return;

    // إذا كان المقطع نفسه قيد المعاينة ويعمل، نوقفه
    if (_previewingEntryId == entry.id && player.playing) {
      _previewSubscription?.cancel();
      _previewSubscription = null;
      _previewingEntryId = null;
      await player.pause();
      notifyListeners();
      return;
    }

    _previewSubscription?.cancel();
    _previewingEntryId = entry.id;
    notifyListeners();

    await player.seek(Duration(milliseconds: entry.startMs));
    if (!player.playing) {
      await player.play();
    }

    _previewSubscription = player.positionStream.listen((pos) async {
      if (pos.inMilliseconds >= entry.endMs) {
        if (_previewLoop) {
          await player.seek(Duration(milliseconds: entry.startMs));
        } else {
          _previewSubscription?.cancel();
          _previewSubscription = null;
          _previewingEntryId = null;
          await player.pause();
          notifyListeners();
        }
      }
    });
  }

  Future<void> togglePlayPause() async {
    if (_sourceFilePath == null) return;
    _previewSubscription?.cancel();
    _previewSubscription = null;
    _previewingEntryId = null;
    if (player.playing) {
      await player.pause();
    } else {
      await player.play();
    }
    notifyListeners();
  }

  Future<void> setSpeed(double value) async {
    _speed = value;
    await player.setSpeed(value);
    notifyListeners();
  }

  Future<void> seekRelative(int deltaMs) async {
    if (_sourceFilePath == null) return;
    _previewSubscription?.cancel();
    _previewSubscription = null;
    _previewingEntryId = null;
    final Duration duration = player.duration ?? Duration.zero;
    int targetMs = player.position.inMilliseconds + deltaMs;
    if (targetMs < 0) targetMs = 0;
    if (duration > Duration.zero && targetMs > duration.inMilliseconds) {
      targetMs = duration.inMilliseconds;
    }
    await player.seek(Duration(milliseconds: targetMs));
  }

  Future<void> replayPendingStart() async {
    final int? start = _pendingStartMs;
    if (start == null) return;
    await player.seek(Duration(milliseconds: start));
    await player.play();
    notifyListeners();
  }

  /// إعادة تشغيل آخر [seconds] ثوانٍ قبل الموضع الحالي للتأكد من التوقيت
  Future<void> replayLastSeconds([int seconds = 3]) async {
    if (_sourceFilePath == null) return;
    _previewSubscription?.cancel();
    _previewSubscription = null;
    _previewingEntryId = null;
    final int targetMs = math.max(
      0,
      player.position.inMilliseconds - (seconds * 1000),
    );
    await player.seek(Duration(milliseconds: targetMs));
    if (!player.playing) {
      await player.play();
    }
    notifyListeners();
  }

  Future<void> cancelPendingStart() async {
    if (_pendingStartMs == null) return;
    _pendingStartMs = null;
    notifyListeners();
  }

  void toggleMark() {
    if (_sourceFilePath == null) return;
    final now = DateTime.now();
    if (_lastMarkTapAt != null &&
        now.difference(_lastMarkTapAt!).inMilliseconds < 150) {
      return;
    }
    _lastMarkTapAt = now;
    final int rawMs = player.position.inMilliseconds;
    final int adjustedMs = math.max(0, rawMs - _latencyOffsetMs);

    if (_pendingStartMs == null) {
      final totalMs = player.duration?.inMilliseconds ?? 0;
      if (totalMs > 0 && adjustedMs >= totalMs - 50) {
        return;
      }
      _pendingStartMs = adjustedMs;
      _scheduleSaveToBackup();
    } else {
      final int start = _pendingStartMs!;
      if (adjustedMs <= start) {
        return;
      }

      _pushUndoSnapshot();
      final hadScript = hasPreloadedScript;
      _entries.add(_buildEntry(start, adjustedMs));

      final totalMs = player.duration?.inMilliseconds ?? 0;
      final atAudioEnd = totalMs > 0 && adjustedMs >= totalMs - 50;
      final scriptFinished = hadScript && !hasPreloadedScript;
      _pendingStartMs = (atAudioEnd || scriptFinished) ? null : adjustedMs;
      _scheduleSaveToBackup();
    }
    notifyListeners();
  }

  TimingEntry _buildEntry(int startMs, int endMs) {
    String? attachedText;
    int entryVerse = _nextVerse;
    int? entryPage = _activePage;
    SegmentType entryType = _activeType;

    String? surahName;

    if (hasPreloadedScript) {
      final item = _preloadedScript[_scriptIndex++];
      attachedText = item.text;
      if (item.verseNumber != null) entryVerse = item.verseNumber!;
      if (item.page != null) entryPage = item.page;
      if (item.segmentType != null) entryType = item.segmentType!;
      surahName = item.surahName;
      _syncCurrentScriptState();
    } else {
      _nextVerse++;
    }

    String? label;
    if (attachedText != null && entryType != SegmentType.quran) {
      label = attachedText;
    } else if (entryType == SegmentType.quran) {
      final surah = surahName ??
          QuranApiService.instance.getSurahNameForAyah(
            page: entryPage,
            ayah: entryVerse,
          );
      if (surah != null && surah.isNotEmpty) {
        label = '$surah ($entryVerse)';
      }
    }

    final String? textArabic = attachedText != null && entryType == SegmentType.quran
        ? attachedText
        : null;

    return TimingEntry(
      id: _idCounter++,
      verseNumber: entryVerse,
      type: entryType,
      page: entryPage,
      startMs: startMs,
      endMs: endMs,
      label: label,
      textArabic: textArabic,
    );
  }

  void adjustLatency(int deltaMs) {
    _latencyOffsetMs = (_latencyOffsetMs + deltaMs).clamp(-1000, 1000);
    SettingsService.instance.setLatencyOffsetMs(_latencyOffsetMs);
    notifyListeners();
  }

  void _pushUndoSnapshot() {
    _undoStack.add(
      _SessionSnapshot(
        entries: List<TimingEntry>.from(_entries),
        nextVerse: _nextVerse,
        scriptIndex: _scriptIndex,
        activePage: _activePage,
      ),
    );
    if (_undoStack.length > _maxUndoHistory) {
      _undoStack.removeAt(0);
    }
  }

  void _sortEntriesByTime() {
    _entries.sort((a, b) {
      final cmp = a.startMs.compareTo(b.startMs);
      return cmp != 0 ? cmp : a.endMs.compareTo(b.endMs);
    });
  }

  void sortEntriesByTime() {
    if (_entries.length < 2) return;
    _pushUndoSnapshot();
    _sortEntriesByTime();
    _scheduleSaveToBackup();
    notifyListeners();
  }

  void updateEntry(TimingEntry updated) {
    final index = _entries.indexWhere((e) => e.id == updated.id);
    if (index != -1) {
      _pushUndoSnapshot();
      _entries[index] = updated;
      _sortEntriesByTime();
      _scheduleSaveToBackup();
      notifyListeners();
    }
  }

  void deleteEntry(int id) {
    final index = _entries.indexWhere((TimingEntry e) => e.id == id);
    if (index == -1) return;
    _pushUndoSnapshot();
    _entries.removeAt(index);
    _renumberFromListOrder();
    if (_entries.isEmpty) {
      unawaited(clearBackup());
    } else {
      _scheduleSaveToBackup();
    }
    notifyListeners();
  }

  int autoGenerateFromDetectedPauses({
    double silenceThreshold = 0.12,
    int minSilenceMs = 600,
  }) {
    final dur = player.duration;
    if (dur == null || dur <= Duration.zero) return 0;

    final splitPoints = WaveformService.instance.detectPauses(
      totalDuration: dur,
      silenceThreshold: silenceThreshold,
      minSilenceMs: minSilenceMs,
    );

    if (splitPoints.isEmpty) return 0;

    _pushUndoSnapshot();
    final allPoints = [0, ...splitPoints, dur.inMilliseconds];
    int countCreated = 0;

    for (int i = 0; i < allPoints.length - 1; i++) {
      final start = allPoints[i];
      final end = allPoints[i + 1];
      if (end - start < 800) continue; // skip slivers under 800ms

      _entries.add(_buildEntry(start, end));
      countCreated++;
    }

    if (countCreated > 0) {
      _sortEntriesByTime();
      _scheduleSaveToBackup();
    } else {
      _undoStack.removeLast();
    }
    notifyListeners();
    return countCreated;
  }

  void undoLast() {
    if (_undoStack.isNotEmpty) {
      final snapshot = _undoStack.removeLast();
      _entries
        ..clear()
        ..addAll(snapshot.entries);
      _nextVerse = snapshot.nextVerse;
      _scriptIndex = snapshot.scriptIndex.clamp(0, _preloadedScript.length);
      if (snapshot.activePage != null) {
        _activePage = snapshot.activePage;
      }
      _syncCurrentScriptState();
      if (_entries.isEmpty) {
        unawaited(clearBackup());
      } else {
        _scheduleSaveToBackup();
      }
      notifyListeners();
      return;
    }
    if (_entries.isEmpty) return;
    _entries.removeLast();
    if (_preloadedScript.isNotEmpty && _scriptIndex > 0) {
      _scriptIndex--;
      _syncCurrentScriptState();
    } else {
      _renumberFromListOrder();
    }
    if (_entries.isEmpty) {
      unawaited(clearBackup());
    } else {
      _scheduleSaveToBackup();
    }
    notifyListeners();
  }

  void clearAll() {
    _debounceSaveTimer?.cancel();
    if (_entries.isNotEmpty) {
      _pushUndoSnapshot();
    }
    _resetEntries();
    unawaited(clearBackup());
    notifyListeners();
  }

  void _resetEntries() {
    _entries.clear();
    _pendingStartMs = null;
    _nextVerse = 1;
  }

  void _renumberFromListOrder() {
    for (int i = 0; i < _entries.length; i++) {
      _entries[i] = _entries[i].copyWith(verseNumber: i + 1);
    }
    _nextVerse = _entries.length + 1;
  }

  /// ═══════════════════════════════════════════════════════════════
  /// نظام الحفظ التلقائي (Auto-Save)
  /// ═══════════════════════════════════════════════════════════════

  void _initAutoSave() {
    _autoSaveTimer =
        Timer.periodic(const Duration(seconds: 30), (_) => _saveToBackup());
  }

  void _scheduleSaveToBackup() {
    _debounceSaveTimer?.cancel();
    _debounceSaveTimer = Timer(const Duration(seconds: 2), () {
      _saveToBackup();
    });
  }

  Future<void> _saveToBackup() async {
    await SessionBackupService.saveBackup(
      entries: _entries,
      nextVerse: _nextVerse,
      idCounter: _idCounter,
      activeType: _activeType,
      activePage: _activePage,
      sourceFilePath: _sourceFilePath,
      preloadedScript: _preloadedScript,
      scriptIndex: _scriptIndex,
      pendingStartMs: _pendingStartMs,
    );
  }

  static Future<SessionBackupInfo?> checkPreviousBackup() {
    return SessionBackupService.checkPreviousBackup();
  }

  Future<String?> restoreSessionFromBackup({bool reloadAudio = true}) async {
    final backupData = await SessionBackupService.loadBackupData();
    if (backupData == null) return null;

    _entries.clear();
    _entries.addAll(backupData.entries);
    _nextVerse = backupData.nextVerse;
    _idCounter = backupData.idCounter;
    if (backupData.activeType != null) {
      _activeType = backupData.activeType!;
    }
    _activePage = backupData.activePage;
    _pendingStartMs = backupData.pendingStartMs;
    if (backupData.preloadedScript != null) {
      _preloadedScript.clear();
      _preloadedScript.addAll(backupData.preloadedScript!);
      _scriptIndex = backupData.scriptIndex;
      _syncCurrentScriptState();
    }

    final savedPath = backupData.sourceFilePath;
    String? lessonId;

    if (reloadAudio && savedPath != null && savedPath.isNotEmpty) {
      if (File(savedPath).existsSync()) {
        lessonId = await loadLocalFile(savedPath, preserveEntries: true);
      } else if (savedPath.startsWith('http://') ||
          savedPath.startsWith('https://')) {
        lessonId = await loadRemoteUrl(savedPath, preserveEntries: true);
      } else {
        _sourceFilePath = savedPath;
      }
    } else if (savedPath != null) {
      _sourceFilePath = savedPath;
    }

    notifyListeners();
    AppLogger.instance
        .info('تم استرجاع ${_entries.length} مقطعاً من الجلسة السابقة');
    return lessonId ??
        (savedPath != null ? generateLessonIdFromPath(savedPath) : null);
  }

  Future<void> clearBackup() {
    return SessionBackupService.clearBackup();
  }

  /// ═══════════════════════════════════════════════════════════════
  /// استيراد البيانات من ملف JSON
  /// ═══════════════════════════════════════════════════════════════

  Future<bool> importFromJsonFile(String filePath) async {
    final outcome = await SessionImportService.importFromJsonFile(filePath);
    if (!outcome.isSuccess) {
      _lastError = outcome.errorMessage;
      notifyListeners();
      return false;
    }

    final result = outcome.data!;
    if (_entries.isNotEmpty) {
      _pushUndoSnapshot();
    }
    _importedLessonId = result.lessonId;
    _importedAudioUrl = result.audioUrl;
    _entries.clear();
    _entries.addAll(result.entries);
    _sortEntriesByTime();
    _idCounter = result.maxId + 1;
    _nextVerse = _entries.length + 1;
    _lastError = null;
    if (_sourceFilePath != null && _entries.isNotEmpty) {
      final resumeMs = _entries.last.endMs;
      if (resumeMs > 0) {
        final dur = player.duration;
        final clampedMs = (dur != null && dur > Duration.zero)
            ? resumeMs.clamp(0, dur.inMilliseconds)
            : resumeMs;
        await player.seek(Duration(milliseconds: clampedMs));
      }
    }
    _scheduleSaveToBackup();
    AppLogger.instance.info('تم استيراد ${_entries.length} مقطع بنجاح');
    notifyListeners();
    return true;
  }

  Future<String?> pickAndImportJsonFile() async {
    try {
      final initialDir = SettingsService.instance.effectiveExportDir;
      final file = await openFile(
        acceptedTypeGroups: const <XTypeGroup>[
          XTypeGroup(label: 'JSON', extensions: <String>['json']),
        ],
        initialDirectory: initialDir,
      );
      if (file == null) return null;

      try {
        final dir = p.dirname(file.path);
        if (dir.isNotEmpty && dir != '.') {
          unawaited(SettingsService.instance.setLastExportDir(dir));
        }
      } catch (_) {}

      final success = await importFromJsonFile(file.path);
      return success ? file.path : null;
    } catch (error, stack) {
      _lastError = '${'errors.load_failed'.tr()}: $error';
      AppLogger.instance.error('خطأ في فتح ملف JSON', error, stack);
      notifyListeners();
      return null;
    }
  }

  @override
  void dispose() {
    _previewSubscription?.cancel();
    _autoSaveTimer?.cancel();
    _debounceSaveTimer?.cancel();
    cancelLoading(notify: false);
    player.dispose();
    super.dispose();
  }
}

class _SessionSnapshot {
  const _SessionSnapshot({
    required this.entries,
    required this.nextVerse,
    required this.scriptIndex,
    required this.activePage,
  });

  final List<TimingEntry> entries;
  final int nextVerse;
  final int scriptIndex;
  final int? activePage;
}

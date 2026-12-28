import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:path/path.dart' as p;
import 'package:nativeapi_flutter/nativeapi_flutter.dart'
    show DropRegion;

import '../controllers/timing_session.dart';
import '../models/timing_entry.dart';
import '../widgets/entries/entries_list.dart';
import '../widgets/session/export_bar.dart';
import '../widgets/common/language_selector.dart';
import '../widgets/player/player_panel.dart';
import '../widgets/player/record_button.dart';
import '../widgets/session/session_metadata_card.dart';
import '../widgets/player/type_selector_chips.dart';
import '../widgets/dialogs/user_guide_dialog.dart';
import '../services/json_export_service.dart';
import '../services/settings_service.dart';
import 'settings_screen.dart';
import '../widgets/common/desktop_window_controls.dart';
import 'package:window_manager/window_manager.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final TimingSession _session = TimingSession();
  final JsonExportService _exportService = JsonExportService();
  final SettingsService _settings = SettingsService.instance;
  final TextEditingController _lessonIdController = TextEditingController();
  final TextEditingController _audioUrlController = TextEditingController();
  final FocusNode _rootFocus = FocusNode(debugLabel: 'root-shortcuts');
  bool _exporting = false;
  bool _isDraggingFile = false;

  @override
  void initState() {
    super.initState();
    _initializeSettings();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkPreviousSession();
    });
  }

  Future<void> _checkPreviousSession() async {
    final backup = await TimingSession.checkPreviousBackup();
    if (backup == null || !mounted) return;

    final shouldResume = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext ctx) {
        final scheme = Theme.of(context).colorScheme;
        return AlertDialog(
          icon: Icon(Icons.history_rounded, size: 36, color: scheme.primary),
          title: Text('dialog.restore_session_title'.tr()),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'dialog.restore_session_desc'.tr(namedArgs: {
                    'file': backup.fileName,
                    'count': backup.segmentCount.toString(),
                  }),
                  style: const TextStyle(fontSize: 13.5, height: 1.5),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.5)),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.audio_file_outlined, size: 22, color: scheme.primary),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          backup.fileName,
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: scheme.primaryContainer,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          '${backup.segmentCount} ${'export.verses_ready'.tr()}',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: scheme.onPrimaryContainer,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text('dialog.start_fresh'.tr()),
            ),
            FilledButton.icon(
              onPressed: () => Navigator.of(ctx).pop(true),
              icon: const Icon(Icons.play_arrow_rounded, size: 18),
              label: Text('dialog.resume_session'.tr()),
            ),
          ],
        );
      },
    );

    if (!mounted) return;
    if (shouldResume == true) {
      final lessonId = await _session.restoreSessionFromBackup();
      if (lessonId != null && lessonId.isNotEmpty) {
        _lessonIdController.text = lessonId;
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.check_circle_outline_rounded, color: Colors.white, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text('dialog.session_resumed_success'.tr(namedArgs: {
                    'count': _session.entries.length.toString(),
                  })),
                ),
              ],
            ),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } else {
      await _session.clearBackup();
    }
  }

  @override
  void dispose() {
    _session.dispose();
    _lessonIdController.dispose();
    _audioUrlController.dispose();
    _rootFocus.dispose();
    super.dispose();
  }

  void _keepShortcutsAlive() {
    _rootFocus.requestFocus();
  }

  Future<void> _togglePlayPause() async {
    await _session.togglePlayPause();
    _keepShortcutsAlive();
  }

  void _mark() {
    _session.toggleMark();
    _keepShortcutsAlive();
  }

  void _cancelPending() {
    _session.cancelPendingStart();
    _keepShortcutsAlive();
  }

  void _seekRelative(int deltaMs) {
    _session.seekRelative(deltaMs);
    _keepShortcutsAlive();
  }

  void _undo() {
    _session.undoLast();
    _keepShortcutsAlive();
  }

  Future<void> _confirmClearAll() async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: Text('dialog.delete_all_question'.tr()),
        content: Text('dialog.delete_all_warning'.tr()),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text('common.cancel'.tr()),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text('dialog.delete_all'.tr()),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      _session.clearAll();
    }
    _keepShortcutsAlive();
  }

  Future<bool> _export() async {
    if (_session.entries.isEmpty) {
      _showSnack('export.no_timestamps_to_export'.tr());
      return false;
    }
    if (_lessonIdController.text.trim().isEmpty) {
      _showSnack('export.enter_lesson_id'.tr(), isError: true);
      return false;
    }
    setState(() => _exporting = true);
    try {
      final result = await _exportService.export(
        lessonId: _lessonIdController.text,
        audioUrl: _audioUrlController.text,
        sourceFilePath: _session.sourceFilePath,
        entries: _session.entries,
      );
      if (!mounted || result == null) return false;
      _showSnack(
        'export.export_success'
            .tr(namedArgs: {'count': result.segmentCount.toString()}),
      );
      await _session.clearBackup();
      return true;
    } catch (error) {
      if (mounted) {
        _showSnack('${'export.export_failed'.tr()}: $error', isError: true);
      }
      return false;
    } finally {
      if (mounted) setState(() => _exporting = false);
      _keepShortcutsAlive();
    }
  }

  void _showSnack(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(
              isError
                  ? Icons.error_outline_rounded
                  : Icons.check_circle_outline_rounded,
              size: 18,
              color: isError
                  ? Theme.of(context).colorScheme.onError
                  : Colors.white70,
            ),
            const SizedBox(width: 10),
            Expanded(child: Text(message)),
          ],
        ),
        backgroundColor: isError ? Theme.of(context).colorScheme.error : null,
        duration: Duration(seconds: isError ? 5 : 3),
      ),
    );
  }

  Future<void> _handleDroppedFiles(List<String> paths) async {
    if (paths.isEmpty) return;
    final path = paths.first;
    final ext = p.extension(path).toLowerCase();

    const audioExts = {
      '.mp3',
      '.wav',
      '.m4a',
      '.aac',
      '.flac',
      '.ogg',
      '.opus',
      '.wma',
    };

    if (audioExts.contains(ext)) {
      final lessonId = await _session.loadLocalFile(path);
      if (!mounted) return;
      if (lessonId != null && lessonId.isNotEmpty) {
        _lessonIdController.text = lessonId;
      }
      if (_session.lastError != null) {
        _showSnack(_session.lastError!, isError: true);
      } else {
        _showSnack(
          'file.loaded_audio'.tr(namedArgs: {'file': p.basename(path)}),
        );
      }
      _keepShortcutsAlive();
    } else if (ext == '.json') {
      final success = await _session.importFromJsonFile(path);
      if (!mounted) return;
      if (success) {
        if (_session.importedLessonId != null &&
            _session.importedLessonId!.isNotEmpty) {
          _lessonIdController.text = _session.importedLessonId!;
        }
        if (_session.importedAudioUrl != null &&
            _session.importedAudioUrl!.isNotEmpty) {
          _audioUrlController.text = _session.importedAudioUrl!;
        }
        _showSnack(
          'import.import_success'.tr(
            namedArgs: {'count': _session.entries.length.toString()},
          ),
        );
      } else if (_session.lastError != null) {
        _showSnack(_session.lastError!, isError: true);
      }
      _keepShortcutsAlive();
    } else {
      _showSnack('errors.unsupported_file'.tr(), isError: true);
      _keepShortcutsAlive();
    }
  }

  SingleActivator _createActivator(String keyString) {
    final parts = keyString.split('+');
    final key = SettingsService.lookupLogicalKey(keyString);
    return SingleActivator(
      key,
      control: parts.contains('Control'),
      shift: parts.contains('Shift'),
      alt: parts.contains('Alt'),
      meta: parts.contains('Meta'),
    );
  }

  Map<ShortcutActivator, VoidCallback> _buildShortcuts() {
    return {
      _createActivator(_settings.shortcuts['play_pause'] ?? 'Space'):
          _togglePlayPause,
      _createActivator(_settings.shortcuts['mark_verse'] ?? 'Enter'): _mark,
      _createActivator(_settings.shortcuts['mark_verse'] ?? 'NumpadEnter'):
          _mark,
      _createActivator(_settings.shortcuts['cancel_pending'] ?? 'Escape'):
          _cancelPending,
      _createActivator(_settings.shortcuts['seek_forward_5s'] ?? 'ArrowRight'):
          () => _seekRelative(5000),
      _createActivator(_settings.shortcuts['seek_backward_5s'] ?? 'ArrowLeft'):
          () => _seekRelative(-5000),
      _createActivator(_settings.shortcuts['seek_forward_30s'] ?? 'ArrowUp'):
          () => _seekRelative(30000),
      _createActivator(_settings.shortcuts['seek_backward_30s'] ?? 'ArrowDown'):
          () => _seekRelative(-30000),
      _createActivator(_settings.shortcuts['undo'] ?? 'Control+Z'): _undo,
      _createActivator(_settings.shortcuts['delete_all'] ?? 'Delete'):
          _confirmClearAll,

      // اختصارات التبديل السريع لأنواع المقاطع
      const SingleActivator(LogicalKeyboardKey.digit1): () =>
          _session.setActiveType(SegmentType.quran),
      const SingleActivator(LogicalKeyboardKey.digit2): () =>
          _session.setActiveType(SegmentType.hadith),
      const SingleActivator(LogicalKeyboardKey.digit3): () =>
          _session.setActiveType(SegmentType.chapter),
      const SingleActivator(LogicalKeyboardKey.digit4): () =>
          _session.setActiveType(SegmentType.dhikr),
      const SingleActivator(LogicalKeyboardKey.digit5): () =>
          _session.setActiveType(SegmentType.custom),
      const SingleActivator(LogicalKeyboardKey.numpad1): () =>
          _session.setActiveType(SegmentType.quran),
      const SingleActivator(LogicalKeyboardKey.numpad2): () =>
          _session.setActiveType(SegmentType.hadith),
      const SingleActivator(LogicalKeyboardKey.numpad3): () =>
          _session.setActiveType(SegmentType.chapter),
      const SingleActivator(LogicalKeyboardKey.numpad4): () =>
          _session.setActiveType(SegmentType.dhikr),
      const SingleActivator(LogicalKeyboardKey.numpad5): () =>
          _session.setActiveType(SegmentType.custom),
    };
  }

  Future<void> _initializeSettings() async {
    if (mounted) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (await UserGuideDialog.shouldShowOnStartup() && mounted) {
          UserGuideDialog.show(context, isFirstLaunch: true);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isLight = Theme.of(context).brightness == Brightness.light;

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 64,
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: scheme.surface,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(
            height: 1,
            color: scheme.outlineVariant.withValues(alpha: isLight ? 0.7 : 0.4),
          ),
        ),
        title: DragToMoveArea(
          child: SizedBox(
            height: 60,
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    boxShadow: [
                      BoxShadow(
                        color: scheme.primary.withValues(alpha: 0.3),
                        blurRadius: 10,
                        spreadRadius: 1,
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.asset(
                      'assets/icons/app_icon.png',
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) => Container(
                        decoration: BoxDecoration(
                          color: scheme.primaryContainer,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          Icons.graphic_eq_rounded,
                          size: 22,
                          color: scheme.onPrimaryContainer,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'app_title'.tr(),
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 16.5,
                            color: scheme.onSurface,
                            letterSpacing: 0.2,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: scheme.primary.withValues(alpha: isLight ? 0.12 : 0.2),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: scheme.primary.withValues(alpha: 0.3),
                            ),
                          ),
                          child: Text(
                            'STUDIO',
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.8,
                              color: scheme.primary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'app_subtitle'.tr(),
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w400,
                        color: scheme.onSurfaceVariant.withValues(alpha: 0.8),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        centerTitle: false,
        actions: [
          // زر الدليل الترحيبي والتعليمات
          IconButton.filledTonal(
            tooltip: 'guide.dialog_title'.tr(),
            style: IconButton.styleFrom(
              backgroundColor: scheme.surfaceContainerHigh.withValues(alpha: 0.6),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () => UserGuideDialog.show(context),
            icon: Icon(Icons.help_outline_rounded, size: 19, color: scheme.primary),
          ),
          const SizedBox(width: 6),

          // زر التبديل السريع بين الوضعين النهاري والليلي
          IconButton.filledTonal(
            tooltip: 'تبديل الوضع (Dark / Light)',
            style: IconButton.styleFrom(
              backgroundColor: scheme.surfaceContainerHigh.withValues(alpha: 0.6),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () {
              final newMode = Theme.of(context).brightness == Brightness.dark
                  ? ThemeMode.light
                  : ThemeMode.dark;
              SettingsService.instance.setThemeMode(newMode);
            },
            icon: Icon(
              Theme.of(context).brightness == Brightness.dark
                  ? Icons.light_mode_rounded
                  : Icons.dark_mode_rounded,
              size: 19,
              color: scheme.primary,
            ),
          ),
          const SizedBox(width: 6),

          // زر الإعدادات
          IconButton.filledTonal(
            tooltip: 'common.settings'.tr(),
            style: IconButton.styleFrom(
              backgroundColor: scheme.surfaceContainerHigh.withValues(alpha: 0.6),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const SettingsScreen()),
            ),
            icon: Icon(Icons.settings_outlined, size: 19, color: scheme.onSurfaceVariant),
          ),
          const SizedBox(width: 6),

          // محدد اللغة
          const LanguageSelector(),

          if (DesktopWindowControls.isSupported) ...[
            const SizedBox(width: 10),
            Container(
              height: 24,
              width: 1,
              color: scheme.outlineVariant.withValues(alpha: isLight ? 0.6 : 0.35),
            ),
            const SizedBox(width: 6),
            const DesktopWindowControls(height: 38),
            const SizedBox(width: 6),
          ] else
            const SizedBox(width: 12),
        ],
      ),
      body: DropRegion(
        onDragEntered: (_) {
          if (!_isDraggingFile) setState(() => _isDraggingFile = true);
        },
        onDragExited: () {
          if (_isDraggingFile) setState(() => _isDraggingFile = false);
        },
        onDropped: (details) {
          if (_isDraggingFile) setState(() => _isDraggingFile = false);
          _handleDroppedFiles(details.filePaths);
        },
        child: Stack(
          children: [
            CallbackShortcuts(
              bindings: _buildShortcuts(),
              child: Focus(
                focusNode: _rootFocus,
                autofocus: true,
                child: Column(
                  children: [
                    // الشريط العلوي للأستوديو
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
                      child: SessionMetadataCard(
                        session: _session,
                        lessonIdController: _lessonIdController,
                        audioUrlController: _audioUrlController,
                      ),
                    ),

                    // منطقة العمل الرئيسية (متجاوبة)
                    Expanded(
                      child: LayoutBuilder(
                        builder:
                            (BuildContext context, BoxConstraints constraints) {
                          final bool wide = constraints.maxWidth >= 940;
                          return wide
                              ? Padding(
                                  padding:
                                      const EdgeInsets.fromLTRB(14, 4, 14, 14),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: <Widget>[
                                      // لوحة التحكم الصوتية والتسجيل
                                      Expanded(
                                        flex: 6,
                                        child: _buildControlPanel(),
                                      ),
                                      const SizedBox(width: 12),
                                      // قائمة الآيات المسجلة
                                      Expanded(
                                        flex: 5,
                                        child: _buildEntriesPanel(),
                                      ),
                                    ],
                                  ),
                                )
                              : Column(
                                  children: <Widget>[
                                    Expanded(
                                        flex: 5, child: _buildControlPanel()),
                                    const Divider(height: 1),
                                    Expanded(
                                        flex: 5, child: _buildEntriesPanel()),
                                  ],
                                );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (_isDraggingFile)
              Positioned.fill(
                child: _buildDropOverlay(scheme),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildDropOverlay(ColorScheme scheme) {
    return IgnorePointer(
      child: Container(
        color: scheme.surface.withValues(alpha: 0.88),
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 8, sigmaY: 8),
          child: Center(
            child: Container(
              margin: const EdgeInsets.all(32),
              padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 36),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest.withValues(alpha: 0.9),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: scheme.primary.withValues(alpha: 0.8),
                  width: 2.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: scheme.primary.withValues(alpha: 0.25),
                    blurRadius: 32,
                    spreadRadius: 4,
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 76,
                    height: 76,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: scheme.primaryContainer,
                      boxShadow: [
                        BoxShadow(
                          color: scheme.primary.withValues(alpha: 0.35),
                          blurRadius: 20,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                    child: Icon(
                      Icons.cloud_upload_rounded,
                      size: 42,
                      color: scheme.primary,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'drop.title'.tr(),
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: scheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'drop.subtitle'.tr(),
                    style: TextStyle(
                      fontSize: 13.5,
                      color: scheme.onSurfaceVariant,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 20),
                  Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    alignment: WrapAlignment.center,
                    children: [
                      _buildDropBadge(
                        icon: Icons.audio_file_rounded,
                        label: 'MP3, WAV, M4A, FLAC, OGG',
                        scheme: scheme,
                      ),
                      _buildDropBadge(
                        icon: Icons.data_object_rounded,
                        label: 'JSON (${'export.verses_ready'.tr()})',
                        scheme: scheme,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDropBadge({
    required IconData icon,
    required String label,
    required ColorScheme scheme,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: scheme.primary.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: scheme.primary.withValues(alpha: 0.3),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: scheme.primary),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: scheme.primary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildControlPanel() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        TypeSelectorChips(session: _session),
        const SizedBox(height: 8),
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                PlayerPanel(session: _session),
                const SizedBox(height: 10),
                RecordButton(session: _session, onPressed: _mark),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildEntriesPanel() {
    final scheme = Theme.of(context).colorScheme;

    return Card(
      margin: EdgeInsets.zero,
      elevation: 1,
      color: scheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.5)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: ListenableBuilder(
              listenable: _session,
              builder: (BuildContext context, Widget? _) {
                return Row(
                  children: <Widget>[
                    Icon(
                      Icons.format_list_numbered_rounded,
                      size: 20,
                      color: scheme.primary,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${'entries.recorded_timestamps'.tr()} (${_session.entries.length})',
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const Spacer(),
                    IconButton(
                      tooltip: 'entries.undo_tooltip'.tr(),
                      onPressed: _session.entries.isEmpty ? null : _undo,
                      icon: const Icon(Icons.undo_rounded, size: 20),
                    ),
                    IconButton(
                      tooltip: 'entries.delete_all_tooltip'.tr(),
                      onPressed:
                          _session.entries.isEmpty ? null : _confirmClearAll,
                      icon: const Icon(Icons.delete_sweep_rounded, size: 20),
                    ),
                  ],
                );
              },
            ),
          ),
          const Divider(height: 1),
          Expanded(child: EntriesList(session: _session)),
          ExportBar(
            session: _session,
            exporting: _exporting,
            onExport: _export,
            lessonId: _lessonIdController.text,
            audioUrl: _audioUrlController.text,
          ),
        ],
      ),
    );
  }
}

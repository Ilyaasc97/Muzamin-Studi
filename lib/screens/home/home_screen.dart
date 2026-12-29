import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:desktop_drop/desktop_drop.dart';

import '../../controllers/timing_session.dart';
import '../../services/json_export_service.dart';
import '../../services/settings_service.dart';
import '../../widgets/dialogs/user_guide_dialog.dart';
import '../../widgets/session/session_metadata_card.dart';
import 'home_drop_handler.dart';
import 'home_shortcuts.dart';
import 'restore_session_dialog.dart';
import 'widgets/home_app_bar.dart';
import 'widgets/home_drop_overlay.dart';
import 'widgets/home_panels.dart';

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
    _session.addListener(_restoreShortcutFocusIfNeeded);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkPreviousSession();
    });
  }

  Future<void> _checkPreviousSession() async {
    final backup = await TimingSession.checkPreviousBackup();
    if (backup == null || !mounted) return;

    final shouldResume = await RestoreSessionDialog.show(
      context,
      fileName: backup.fileName,
      segmentCount: backup.segmentCount,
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
                const Icon(
                  Icons.check_circle_outline_rounded,
                  color: Colors.white,
                  size: 18,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'dialog.session_resumed_success'.tr(namedArgs: {
                      'count': _session.entries.length.toString(),
                    }),
                  ),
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
    _session.removeListener(_restoreShortcutFocusIfNeeded);
    _session.dispose();
    _lessonIdController.dispose();
    _audioUrlController.dispose();
    _rootFocus.dispose();
    super.dispose();
  }

  void _keepShortcutsAlive() {
    _rootFocus.requestFocus();
  }

  void _restoreShortcutFocusIfNeeded() {
    if (!mounted) return;
    if (ModalRoute.of(context)?.isCurrent != true) return;
    final focused = FocusManager.instance.primaryFocus;
    if (focused == _rootFocus) return;
    final ctx = focused?.context;
    if (ctx != null && ctx.findAncestorWidgetOfExactType<EditableText>() != null) {
      return;
    }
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
    return Scaffold(
      appBar: const HomeAppBar(),
      body: DropTarget(
        onDragEntered: (_) {
          if (!_isDraggingFile) setState(() => _isDraggingFile = true);
        },
        onDragExited: (_) {
          if (_isDraggingFile) setState(() => _isDraggingFile = false);
        },
        onDragDone: (details) {
          if (_isDraggingFile) setState(() => _isDraggingFile = false);
          handleHomeDroppedFiles(
            context: context,
            paths: details.files.map((f) => f.path).toList(),
            session: _session,
            lessonIdController: _lessonIdController,
            audioUrlController: _audioUrlController,
            isMounted: () => mounted,
            showSnack: _showSnack,
            keepShortcutsAlive: _keepShortcutsAlive,
          );
        },
        child: Stack(
          children: [
            CallbackShortcuts(
              bindings: buildHomeShortcuts(
                settings: _settings,
                session: _session,
                onTogglePlayPause: _togglePlayPause,
                onMark: _mark,
                onCancelPending: _cancelPending,
                onSeekRelative: _seekRelative,
                onUndo: _undo,
                onDeleteAll: _confirmClearAll,
              ),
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
                                        child: HomeControlPanel(
                                          session: _session,
                                          onMark: _mark,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      // قائمة الآيات المسجلة
                                      Expanded(
                                        flex: 5,
                                        child: HomeEntriesPanel(
                                          session: _session,
                                          exporting: _exporting,
                                          onExport: _export,
                                          onUndo: _undo,
                                          onConfirmClearAll: _confirmClearAll,
                                          lessonId: _lessonIdController.text,
                                          audioUrl: _audioUrlController.text,
                                        ),
                                      ),
                                    ],
                                  ),
                                )
                              : Column(
                                  children: <Widget>[
                                    Expanded(
                                      flex: 5,
                                      child: HomeControlPanel(
                                        session: _session,
                                        onMark: _mark,
                                      ),
                                    ),
                                    const Divider(height: 1),
                                    Expanded(
                                      flex: 5,
                                      child: HomeEntriesPanel(
                                        session: _session,
                                        exporting: _exporting,
                                        onExport: _export,
                                        onUndo: _undo,
                                        onConfirmClearAll: _confirmClearAll,
                                        lessonId: _lessonIdController.text,
                                        audioUrl: _audioUrlController.text,
                                      ),
                                    ),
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
              const Positioned.fill(
                child: HomeDropOverlay(),
              ),
          ],
        ),
      ),
    );
  }
}

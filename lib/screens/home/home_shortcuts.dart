import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../controllers/timing_session.dart';
import '../../models/timing_entry.dart';
import '../../services/settings_service.dart';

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

Map<ShortcutActivator, VoidCallback> buildHomeShortcuts({
  required SettingsService settings,
  required TimingSession session,
  required VoidCallback onTogglePlayPause,
  required VoidCallback onMark,
  required VoidCallback onCancelPending,
  required void Function(int deltaMs) onSeekRelative,
  required VoidCallback onUndo,
  required VoidCallback onDeleteAll,
}) {
  return {
    _createActivator(settings.shortcuts['play_pause'] ?? 'Space'):
        onTogglePlayPause,
    _createActivator(settings.shortcuts['mark_verse'] ?? 'Enter'): onMark,
    _createActivator(settings.shortcuts['mark_verse'] ?? 'NumpadEnter'): onMark,
    _createActivator(settings.shortcuts['cancel_pending'] ?? 'Escape'):
        onCancelPending,
    _createActivator(settings.shortcuts['seek_forward_5s'] ?? 'ArrowRight'):
        () => onSeekRelative(5000),
    _createActivator(settings.shortcuts['seek_backward_5s'] ?? 'ArrowLeft'):
        () => onSeekRelative(-5000),
    _createActivator(settings.shortcuts['seek_forward_30s'] ?? 'ArrowUp'):
        () => onSeekRelative(30000),
    _createActivator(settings.shortcuts['seek_backward_30s'] ?? 'ArrowDown'):
        () => onSeekRelative(-30000),
    _createActivator(settings.shortcuts['undo'] ?? 'Control+Z'): onUndo,
    _createActivator(settings.shortcuts['delete_all'] ?? 'Delete'): onDeleteAll,

    // اختصارات التبديل السريع لأنواع المقاطع
    const SingleActivator(LogicalKeyboardKey.digit1): () =>
        session.setActiveType(SegmentType.quran),
    const SingleActivator(LogicalKeyboardKey.digit2): () =>
        session.setActiveType(SegmentType.hadith),
    const SingleActivator(LogicalKeyboardKey.digit3): () =>
        session.setActiveType(SegmentType.chapter),
    const SingleActivator(LogicalKeyboardKey.digit4): () =>
        session.setActiveType(SegmentType.dhikr),
    const SingleActivator(LogicalKeyboardKey.digit5): () =>
        session.setActiveType(SegmentType.custom),
    const SingleActivator(LogicalKeyboardKey.numpad1): () =>
        session.setActiveType(SegmentType.quran),
    const SingleActivator(LogicalKeyboardKey.numpad2): () =>
        session.setActiveType(SegmentType.hadith),
    const SingleActivator(LogicalKeyboardKey.numpad3): () =>
        session.setActiveType(SegmentType.chapter),
    const SingleActivator(LogicalKeyboardKey.numpad4): () =>
        session.setActiveType(SegmentType.dhikr),
    const SingleActivator(LogicalKeyboardKey.numpad5): () =>
        session.setActiveType(SegmentType.custom),
  };
}

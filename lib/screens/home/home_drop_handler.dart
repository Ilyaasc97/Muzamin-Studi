import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;

import '../../controllers/timing_session.dart';
import '../../widgets/common/preserve_entries_dialog.dart';

typedef HomeSnackCallback = void Function(String message, {bool isError});

Future<void> handleHomeDroppedFiles({
  required BuildContext context,
  required List<String> paths,
  required TimingSession session,
  required TextEditingController lessonIdController,
  required TextEditingController audioUrlController,
  required bool Function() isMounted,
  required HomeSnackCallback showSnack,
  required VoidCallback keepShortcutsAlive,
}) async {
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
    final preserve = await confirmPreserveEntriesIfNeeded(context, session);
    if (preserve == null || !isMounted()) return;
    final lessonId = await session.loadLocalFile(path, preserveEntries: preserve);
    if (!isMounted()) return;
    if (lessonId != null && lessonId.isNotEmpty) {
      lessonIdController.text = lessonId;
    }
    if (session.lastError != null) {
      showSnack(session.lastError!, isError: true);
    } else {
      showSnack(
        'file.loaded_audio'.tr(namedArgs: {'file': p.basename(path)}),
      );
    }
    keepShortcutsAlive();
  } else if (ext == '.json') {
    final success = await session.importFromJsonFile(path);
    if (!isMounted()) return;
    if (success) {
      if (session.importedLessonId != null &&
          session.importedLessonId!.isNotEmpty) {
        lessonIdController.text = session.importedLessonId!;
      }
      if (session.importedAudioUrl != null &&
          session.importedAudioUrl!.isNotEmpty) {
        audioUrlController.text = session.importedAudioUrl!;
      }
      showSnack(
        'import.import_success'.tr(
          namedArgs: {'count': session.entries.length.toString()},
        ),
      );
    } else if (session.lastError != null) {
      showSnack(session.lastError!, isError: true);
    }
    keepShortcutsAlive();
  } else {
    showSnack('errors.unsupported_file'.tr(), isError: true);
    keepShortcutsAlive();
  }
}

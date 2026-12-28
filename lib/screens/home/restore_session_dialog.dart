import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

class RestoreSessionDialog extends StatelessWidget {
  const RestoreSessionDialog({
    super.key,
    required this.fileName,
    required this.segmentCount,
  });

  final String fileName;
  final int segmentCount;

  static Future<bool?> show(
    BuildContext context, {
    required String fileName,
    required int segmentCount,
  }) {
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => RestoreSessionDialog(
        fileName: fileName,
        segmentCount: segmentCount,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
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
                'file': fileName,
                'count': segmentCount.toString(),
              }),
              style: const TextStyle(fontSize: 13.5, height: 1.5),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: scheme.outlineVariant.withValues(alpha: 0.5),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.audio_file_outlined,
                    size: 22,
                    color: scheme.primary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      fileName,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: scheme.primaryContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '$segmentCount ${'export.verses_ready'.tr()}',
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
          onPressed: () => Navigator.of(context).pop(false),
          child: Text('dialog.start_fresh'.tr()),
        ),
        FilledButton.icon(
          onPressed: () => Navigator.of(context).pop(true),
          icon: const Icon(Icons.play_arrow_rounded, size: 18),
          label: Text('dialog.resume_session'.tr()),
        ),
      ],
    );
  }
}

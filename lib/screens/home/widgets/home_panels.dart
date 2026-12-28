import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../../controllers/timing_session.dart';
import '../../../widgets/entries/entries_list.dart';
import '../../../widgets/player/player_panel.dart';
import '../../../widgets/player/record_button.dart';
import '../../../widgets/player/type_selector_chips.dart';
import '../../../widgets/session/export_bar.dart';

class HomeControlPanel extends StatelessWidget {
  const HomeControlPanel({
    super.key,
    required this.session,
    required this.onMark,
  });

  final TimingSession session;
  final VoidCallback onMark;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        TypeSelectorChips(session: session),
        const SizedBox(height: 8),
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                PlayerPanel(session: session),
                const SizedBox(height: 10),
                RecordButton(session: session, onPressed: onMark),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class HomeEntriesPanel extends StatelessWidget {
  const HomeEntriesPanel({
    super.key,
    required this.session,
    required this.exporting,
    required this.onExport,
    required this.onUndo,
    required this.onConfirmClearAll,
    required this.lessonId,
    required this.audioUrl,
  });

  final TimingSession session;
  final bool exporting;
  final Future<bool> Function() onExport;
  final VoidCallback onUndo;
  final VoidCallback onConfirmClearAll;
  final String lessonId;
  final String audioUrl;

  @override
  Widget build(BuildContext context) {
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
              listenable: session,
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
                      '${'entries.recorded_timestamps'.tr()} (${session.entries.length})',
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const Spacer(),
                    IconButton(
                      tooltip: 'entries.undo_tooltip'.tr(),
                      onPressed: session.entries.isEmpty ? null : onUndo,
                      icon: const Icon(Icons.undo_rounded, size: 20),
                    ),
                    IconButton(
                      tooltip: 'entries.delete_all_tooltip'.tr(),
                      onPressed:
                          session.entries.isEmpty ? null : onConfirmClearAll,
                      icon: const Icon(Icons.delete_sweep_rounded, size: 20),
                    ),
                  ],
                );
              },
            ),
          ),
          const Divider(height: 1),
          Expanded(child: EntriesList(session: session)),
          ExportBar(
            session: session,
            exporting: exporting,
            onExport: onExport,
            lessonId: lessonId,
            audioUrl: audioUrl,
          ),
        ],
      ),
    );
  }
}

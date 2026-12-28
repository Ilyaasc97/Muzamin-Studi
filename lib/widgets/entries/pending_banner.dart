import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';

import '../../controllers/timing_session.dart';
import '../../models/timing_entry.dart';

class PendingBanner extends StatelessWidget {
  const PendingBanner({super.key, required this.session});

  final TimingSession session;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: session,
      builder: (BuildContext context, Widget? _) {
        if (!session.hasPendingStart) return const SizedBox.shrink();
        final scheme = Theme.of(context).colorScheme;
        final type = session.activeType;

        return Container(
          decoration: BoxDecoration(
            color: scheme.surface,
            border: Border(
              bottom: BorderSide(
                color: scheme.error.withValues(alpha: 0.3),
                width: 1,
              ),
            ),
            boxShadow: [
              BoxShadow(
                color: scheme.error.withValues(alpha: 0.08),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Card(
            margin: const EdgeInsets.fromLTRB(14, 6, 14, 6),
            color: scheme.errorContainer,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
              side: BorderSide(color: scheme.error.withValues(alpha: 0.6)),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Row(
                children: <Widget>[
                  Icon(Icons.radio_button_checked_rounded,
                      color: scheme.onErrorContainer, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'recording.pending_banner'.tr(namedArgs: {
                        'type': type.nameKey.tr(),
                        'count': session.nextVerse.toString(),
                        'start':
                            TimingEntry.formatTime(session.pendingStartMs ?? 0),
                        'hint': 'recording.press_enter_at_end'.tr(),
                      }),
                      style: TextStyle(
                        color: scheme.onErrorContainer,
                        fontWeight: FontWeight.w500,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  IconButton(
                    tooltip: 'recording.cancel_tooltip'.tr(),
                    visualDensity: VisualDensity.compact,
                    style: IconButton.styleFrom(
                      backgroundColor: scheme.error.withValues(alpha: 0.15),
                      padding: const EdgeInsets.all(6),
                      minimumSize: const Size(28, 28),
                    ),
                    onPressed: () => session.cancelPendingStart(),
                    icon: Icon(
                      Icons.close_rounded,
                      color: scheme.onErrorContainer,
                      size: 16,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

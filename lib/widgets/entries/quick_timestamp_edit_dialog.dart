import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';

import '../../controllers/timing_session.dart';
import '../../models/timing_entry.dart';

class QuickTimestampEditDialog extends StatefulWidget {
  const QuickTimestampEditDialog({
    super.key,
    required this.entry,
    required this.session,
  });

  final TimingEntry entry;
  final TimingSession session;

  @override
  State<QuickTimestampEditDialog> createState() =>
      _QuickTimestampEditDialogState();
}

class _QuickTimestampEditDialogState extends State<QuickTimestampEditDialog> {
  late int _startMs;
  late int _endMs;

  @override
  void initState() {
    super.initState();
    _startMs = widget.entry.startMs;
    _endMs = widget.entry.endMs;
  }

  void _adjustStart(int delta) {
    setState(() {
      _startMs = math.max(0, math.min(_startMs + delta, _endMs - 50));
    });
  }

  void _adjustEnd(int delta) {
    final maxLimit =
        widget.session.player.duration?.inMilliseconds ?? 999999999;
    setState(() {
      _endMs = math.min(maxLimit, math.max(_endMs + delta, _startMs + 50));
    });
  }

  void _setStartToCurrentPlayhead() {
    final currentPos = widget.session.player.position.inMilliseconds;
    if (currentPos < _endMs) {
      setState(() => _startMs = currentPos);
    }
  }

  void _setEndToCurrentPlayhead() {
    final currentPos = widget.session.player.position.inMilliseconds;
    if (currentPos > _startMs) {
      setState(() => _endMs = currentPos);
    }
  }

  Future<void> _preview() async {
    final tempEntry = widget.entry.copyWith(startMs: _startMs, endMs: _endMs);
    await widget.session.playEntryPreview(tempEntry);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final durationSec = ((_endMs - _startMs) / 1000).toStringAsFixed(2);

    return AlertDialog(
      title: Row(
        children: [
          Icon(Icons.av_timer_rounded, color: scheme.primary, size: 22),
          const SizedBox(width: 8),
          Text('entries.quick_edit_time'.tr()),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: scheme.primaryContainer,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              '${widget.entry.type.shortNameKey.tr()} #${widget.entry.verseNumber}',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: scheme.onPrimaryContainer,
              ),
            ),
          ),
        ],
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            StreamBuilder<Duration>(
              stream: widget.session.player.positionStream,
              builder: (context, snap) {
                final posMs = snap.data?.inMilliseconds ??
                    widget.session.player.position.inMilliseconds;
                return Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color:
                        scheme.surfaceContainerHighest.withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                        color: scheme.outlineVariant.withValues(alpha: 0.5)),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.play_arrow_outlined,
                          size: 16, color: scheme.primary),
                      const SizedBox(width: 6),
                      Text(
                        'entries.use_current_pos'.tr(),
                        style: const TextStyle(fontSize: 12),
                      ),
                      const Spacer(),
                      Text(
                        TimingEntry.formatTime(posMs),
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontWeight: FontWeight.bold,
                          color: scheme.primary,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: 14),
            _buildTimeSection(
              title: 'entries.start_time'.tr(),
              timeMs: _startMs,
              onAdjust: _adjustStart,
              onSetCurrent: _setStartToCurrentPlayhead,
              color: scheme.primary,
              scheme: scheme,
            ),
            const SizedBox(height: 12),
            _buildTimeSection(
              title: 'entries.end_time'.tr(),
              timeMs: _endMs,
              onAdjust: _adjustEnd,
              onSetCurrent: _setEndToCurrentPlayhead,
              color: Colors.deepOrange,
              scheme: scheme,
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: scheme.surface,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                    color: scheme.outlineVariant.withValues(alpha: 0.4)),
              ),
              child: Row(
                children: [
                  Text(
                    '${'entries.duration'.tr()}: ',
                    style: const TextStyle(fontSize: 12.5),
                  ),
                  Text(
                    '$durationSec s',
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                  const Spacer(),
                  FilledButton.tonalIcon(
                    onPressed: _preview,
                    style: FilledButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 6),
                    ),
                    icon: const Icon(Icons.play_circle_fill_rounded, size: 16),
                    label: Text('entries.preview_clip'.tr()),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text('common.cancel'.tr()),
        ),
        FilledButton(
          onPressed: () {
            final updated =
                widget.entry.copyWith(startMs: _startMs, endMs: _endMs);
            Navigator.of(context).pop(updated);
          },
          child: Text('entries.save_time'.tr()),
        ),
      ],
    );
  }

  Widget _buildTimeSection({
    required String title,
    required int timeMs,
    required void Function(int) onAdjust,
    required VoidCallback onSetCurrent,
    required Color color,
    required ColorScheme scheme,
  }) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(
                title,
                style:
                    const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
              ),
              const Spacer(),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  TimingEntry.formatTime(timeMs),
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filledTonal(
                tooltip: 'entries.use_current_pos'.tr(),
                visualDensity: VisualDensity.compact,
                iconSize: 16,
                onPressed: onSetCurrent,
                icon: const Icon(Icons.my_location_rounded),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              _nudgeChip('-500ms', () => onAdjust(-500), scheme),
              _nudgeChip('-100ms', () => onAdjust(-100), scheme),
              _nudgeChip('-50ms', () => onAdjust(-50), scheme),
              _nudgeChip('+50ms', () => onAdjust(50), scheme),
              _nudgeChip('+100ms', () => onAdjust(100), scheme),
              _nudgeChip('+500ms', () => onAdjust(500), scheme),
            ],
          ),
        ],
      ),
    );
  }

  Widget _nudgeChip(String label, VoidCallback onTap, ColorScheme scheme) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHighest.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(6),
          border:
              Border.all(color: scheme.outlineVariant.withValues(alpha: 0.4)),
        ),
        child: Text(
          label,
          style: const TextStyle(fontFamily: 'monospace', fontSize: 11),
        ),
      ),
    );
  }
}

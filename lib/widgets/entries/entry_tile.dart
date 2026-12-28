import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';

import '../../models/timing_entry.dart';
import '../../services/quran_font_service.dart';

class EntryTile extends StatelessWidget {
  const EntryTile({
    super.key,
    required this.entry,
    required this.isCurrent,
    required this.isPlaying,
    required this.onDelete,
    required this.onPlay,
    required this.onEdit,
    required this.onQuickEditTime,
  });

  final TimingEntry entry;
  final bool isCurrent;
  final bool isPlaying;
  final VoidCallback onDelete;
  final VoidCallback onPlay;
  final VoidCallback onEdit;
  final VoidCallback onQuickEditTime;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final brightness = Theme.of(context).brightness;
    final isLight = brightness == Brightness.light;
    final typeColor = entry.type.colorFor(brightness);
    final typeBg = entry.type.bgBadgeFor(brightness);

    return Stack(
      children: [
        Card(
          margin: EdgeInsets.zero,
          elevation: isCurrent ? 1 : 0,
          color: isCurrent
              ? (isLight
                  ? scheme.primaryContainer.withValues(alpha: 0.4)
                  : typeColor.withValues(alpha: 0.15))
              : scheme.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(
              color: isCurrent
                  ? (isLight ? scheme.primary : typeColor)
                  : scheme.outlineVariant.withValues(alpha: isLight ? 0.6 : 0.3),
              width: isCurrent ? 1.5 : 1,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: ListTile(
            dense: true,
            onTap: onPlay,
            contentPadding: EdgeInsets.only(
              left: isCurrent ? 14 : 10,
              right: 10,
              top: 2,
              bottom: 2,
            ),
            leading: Container(
              width: 36,
              height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: typeBg,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                entry.type.icon,
                size: 20,
                color: typeColor,
              ),
            ),
            title: Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: typeBg,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    '${entry.type.shortNameKey.tr()} #${entry.verseNumber}',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 11.5,
                      color: typeColor,
                    ),
                  ),
                ),
                if (entry.page != null) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 5, vertical: 1.5),
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerHighest
                          .withValues(alpha: isLight ? 0.6 : 0.4),
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(
                        color: scheme.outlineVariant
                            .withValues(alpha: isLight ? 0.8 : 0.5),
                      ),
                    ),
                    child: Text(
                      '${'edit.page'.tr()} ${entry.page}',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.bold,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
                if (entry.label != null && entry.label!.isNotEmpty) ...[
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      entry.label!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ] else ...[
                  const Spacer(),
                ],
              ],
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 3),
                Directionality(
                  textDirection: ui.TextDirection.ltr,
                  child: Tooltip(
                    message: 'entries.quick_edit_time'.tr(),
                    child: InkWell(
                      onTap: onQuickEditTime,
                      borderRadius: BorderRadius.circular(6),
                      child: Container(
                        margin: const EdgeInsets.only(top: 2, bottom: 2),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2.5),
                        decoration: BoxDecoration(
                          color: isCurrent
                              ? (isLight
                                  ? scheme.primary.withValues(alpha: 0.12)
                                  : typeColor.withValues(alpha: 0.2))
                              : scheme.surfaceContainerHighest
                                  .withValues(alpha: 0.45),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: isCurrent
                                ? (isLight
                                    ? scheme.primary.withValues(alpha: 0.3)
                                    : typeColor.withValues(alpha: 0.4))
                                : scheme.outlineVariant.withValues(alpha: 0.3),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.access_time_rounded,
                              size: 13,
                              color: isCurrent
                                  ? (isLight ? scheme.primary : typeColor)
                                  : scheme.onSurfaceVariant,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              '${TimingEntry.formatTime(entry.startMs)} → ${TimingEntry.formatTime(entry.endMs)}  (${(entry.durationMs / 1000).toStringAsFixed(1)}s)',
                              style: TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 12,
                                fontWeight: isCurrent
                                    ? FontWeight.bold
                                    : FontWeight.w500,
                                color: isCurrent
                                    ? (isLight ? scheme.primary : typeColor)
                                    : scheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(width: 4),
                            Icon(
                              Icons.edit_note_rounded,
                              size: 14,
                              color: isCurrent
                                  ? (isLight ? scheme.primary : typeColor)
                                  : scheme.outline,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                if (entry.textArabic != null && entry.textArabic!.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      entry.textArabic!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textDirection: ui.TextDirection.rtl,
                      style: TextStyle(
                        fontFamily:
                            QuranFontService.getFontFamilyForPage(entry.page),
                        fontSize: 16,
                        height: 1.65,
                        color: isCurrent
                            ? scheme.onSurface
                            : scheme.onSurface.withValues(alpha: 0.85),
                      ),
                    ),
                  ),
              ],
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: 'entries.quick_edit_time'.tr(),
                  onPressed: onQuickEditTime,
                  icon: const Icon(Icons.av_timer_rounded, size: 19),
                ),
                IconButton(
                  tooltip: 'entries.edit_tooltip'.tr(),
                  onPressed: onEdit,
                  icon: const Icon(Icons.edit_outlined, size: 18),
                ),
                IconButton(
                  tooltip: isPlaying
                      ? 'entries.verify_pause'.tr()
                      : 'entries.verify_play'.tr(),
                  onPressed: onPlay,
                  icon: Icon(
                    isPlaying
                        ? Icons.pause_circle_filled_rounded
                        : Icons.play_circle_outline_rounded,
                    color: isPlaying ? scheme.primary : typeColor,
                    size: 22,
                  ),
                ),
                IconButton(
                  tooltip: 'entries.delete_entry'.tr(),
                  onPressed: onDelete,
                  icon: Icon(Icons.delete_outline_rounded,
                      color: scheme.error, size: 19),
                ),
              ],
            ),
          ),
        ),
        // شريط مؤشر متحرك على اليسار للعنصر النشط حالياً
        Positioned(
          left: 1.5,
          top: 1.5,
          bottom: 1.5,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            width: isCurrent ? 3 : 0,
            decoration: BoxDecoration(
              color: typeColor,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(8.5),
                bottomLeft: Radius.circular(8.5),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

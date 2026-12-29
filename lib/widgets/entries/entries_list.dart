import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';

import '../../controllers/timing_session.dart';
import '../../models/timing_entry.dart';
import 'entries_empty_placeholder.dart';
import 'entry_tile.dart';
import 'pending_banner.dart';
import 'quick_timestamp_edit_dialog.dart';
import 'segment_edit_dialog.dart';

class EntriesList extends StatefulWidget {
  const EntriesList({super.key, required this.session});

  final TimingSession session;

  @override
  State<EntriesList> createState() => _EntriesListState();
}

class _EntriesListState extends State<EntriesList> {
  final ScrollController _scrollController = ScrollController();
  int _previousCount = 0;
  SegmentType? _filterType; // null = عرض الكل

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.session,
      builder: (BuildContext context, Widget? _) {
        final List<TimingEntry> allEntries = widget.session.entries;
        final List<TimingEntry> displayedEntries = _filterType == null
            ? allEntries
            : allEntries.where((e) => e.type == _filterType).toList();

        if (allEntries.length > _previousCount) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (_scrollController.hasClients) {
              _scrollController.animateTo(
                _scrollController.position.maxScrollExtent,
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeOut,
              );
            }
          });
        }
        _previousCount = allEntries.length;

        return Column(
          children: <Widget>[
            PendingBanner(session: widget.session),
            if (widget.session.hasOverlaps)
              Container(
                margin: const EdgeInsets.fromLTRB(14, 4, 14, 4),
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: Theme.of(context)
                      .colorScheme
                      .errorContainer
                      .withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: Theme.of(context)
                        .colorScheme
                        .error
                        .withValues(alpha: 0.45),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.warning_amber_rounded,
                      size: 16,
                      color: Theme.of(context).colorScheme.error,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'entries.overlap_warning'.tr(
                          namedArgs: {
                            'count': widget.session.overlappingEntryIds.length
                                .toString(),
                          },
                        ),
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: Theme.of(context).colorScheme.onErrorContainer,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            if (allEntries.isNotEmpty) _buildFilterBar(allEntries),
            Expanded(
              child: displayedEntries.isEmpty
                  ? EntriesEmptyPlaceholder(
                      hasFile: widget.session.sourceFilePath != null,
                      isFiltered: _filterType != null,
                    )
                  : StreamBuilder<Duration>(
                      stream: widget.session.player.positionStream,
                      builder: (context, posSnap) {
                        final currentPosMs =
                            posSnap.data?.inMilliseconds ?? 0;

                        return RepaintBoundary(
                          child: ListView.separated(
                            controller: _scrollController,
                          padding: const EdgeInsets.fromLTRB(14, 4, 14, 12),
                          itemCount: displayedEntries.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 6),
                          itemBuilder: (BuildContext context, int index) {
                            final TimingEntry entry = displayedEntries[index];
                            final bool isPlayingPreview =
                                widget.session.previewingEntryId == entry.id &&
                                    widget.session.player.playing;
                            final bool isCurrent = isPlayingPreview ||
                                (currentPosMs >= entry.startMs &&
                                    currentPosMs <= entry.endMs);

                            return EntryTile(
                              entry: entry,
                              isCurrent: isCurrent,
                              isPlaying: isPlayingPreview ||
                                  (isCurrent && widget.session.player.playing),
                              onDelete: () =>
                                  widget.session.deleteEntry(entry.id),
                              onPlay: () =>
                                  widget.session.playEntryPreview(entry),
                              onEdit: () async {
                                final updated = await showDialog<TimingEntry>(
                                  context: context,
                                  builder: (_) =>
                                      SegmentEditDialog(entry: entry),
                                );
                                if (updated != null) {
                                  widget.session.updateEntry(updated);
                                }
                              },
                              onQuickEditTime: () async {
                                final updated = await showDialog<TimingEntry>(
                                  context: context,
                                  builder: (_) => QuickTimestampEditDialog(
                                    entry: entry,
                                    session: widget.session,
                                  ),
                                );
                                if (updated != null) {
                                  widget.session.updateEntry(updated);
                                }
                              },
                            );
                          },
                          ),
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildFilterBar(List<TimingEntry> entries) {
    final scheme = Theme.of(context).colorScheme;
    final isLight = Theme.of(context).brightness == Brightness.light;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border(
          bottom: BorderSide(
            color: scheme.outlineVariant.withValues(alpha: isLight ? 0.35 : 0.25),
            width: 1,
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isLight ? 0.05 : 0.15),
            blurRadius: 5,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            ChoiceChip(
              label: Text('${'filter.all'.tr()} (${entries.length})'),
              selected: _filterType == null,
              onSelected: (_) => setState(() => _filterType = null),
            ),
            const SizedBox(width: 6),
            ...SegmentType.values.map((type) {
              final count = entries.where((e) => e.type == type).length;
              if (count == 0) return const SizedBox.shrink();
              final isSelected = _filterType == type;
              final brightness = Theme.of(context).brightness;
              return Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(
                  avatar: Icon(type.icon,
                      size: 14, color: type.colorFor(brightness)),
                  label: Text('${type.shortNameKey.tr()} ($count)'),
                  selected: isSelected,
                  selectedColor: type.bgBadgeFor(brightness),
                  onSelected: (_) => setState(() {
                    _filterType = isSelected ? null : type;
                  }),
                ),
              );
            }),
            const SizedBox(width: 6),
            ActionChip(
              avatar: Icon(
                widget.session.isPreviewLoop
                    ? Icons.repeat_on_rounded
                    : Icons.repeat_rounded,
                size: 15,
                color: widget.session.isPreviewLoop
                    ? scheme.primary
                    : Theme.of(context).hintColor,
              ),
              label: Text(
                'entries.loop_preview'.tr(),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: widget.session.isPreviewLoop
                      ? FontWeight.bold
                      : FontWeight.normal,
                  color: widget.session.isPreviewLoop ? scheme.primary : null,
                ),
              ),
              backgroundColor: widget.session.isPreviewLoop
                  ? scheme.primaryContainer.withValues(alpha: 0.35)
                  : null,
              side: widget.session.isPreviewLoop
                  ? BorderSide(color: scheme.primary.withValues(alpha: 0.5))
                  : null,
              onPressed: () => widget.session.togglePreviewLoop(),
              tooltip: 'entries.loop_preview_tooltip'.tr(),
            ),
          ],
        ),
      ),
    );
  }
}

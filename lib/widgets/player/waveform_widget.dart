import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:easy_localization/easy_localization.dart';
import '../../models/timing_entry.dart';
import 'waveform_painter.dart';

export 'waveform_painter.dart' show WaveformEdgeType;

class WaveformWidget extends StatefulWidget {
  const WaveformWidget({
    super.key,
    required this.peaks,
    required this.position,
    this.positionListenable,
    required this.duration,
    required this.entries,
    required this.onSeek,
    this.onEntryChanged,
    this.pendingStartMs,
    this.activeType = SegmentType.quran,
    this.height = 140,
  });

  final List<double> peaks;
  final Duration position;
  final ValueListenable<Duration>? positionListenable;
  final Duration duration;
  final List<TimingEntry> entries;
  final void Function(Duration) onSeek;
  final void Function(TimingEntry updatedEntry)? onEntryChanged;
  final int? pendingStartMs;
  final SegmentType activeType;
  final double height;

  @override
  State<WaveformWidget> createState() => _WaveformWidgetState();
}

class _WaveformWidgetState extends State<WaveformWidget> {
  final ScrollController _scrollController = ScrollController();
  double _zoomLevel = 1.0; // 1.0 = fit to container width, 2.0 = 2x, etc.
  double? _hoverMs;
  bool _isDraggingSeek = false;
  bool _isDraggingEdge = false;
  HoveredEdge? _hoveredEdge;
  ActiveDragEdge? _activeDrag;

  static const double _edgeHitThreshold = 8.0;

  @override
  void initState() {
    super.initState();
    widget.positionListenable?.addListener(_onPositionTick);
  }

  @override
  void dispose() {
    widget.positionListenable?.removeListener(_onPositionTick);
    _scrollController.dispose();
    super.dispose();
  }

  void _onPositionTick() {
    final pos = widget.positionListenable?.value;
    if (pos != null) {
      _maybeAutoScroll(pos);
    }
  }

  void _maybeAutoScroll(Duration pos) {
    if (_zoomLevel > 1.0 &&
        !_isDraggingSeek &&
        !_isDraggingEdge &&
        _scrollController.hasClients &&
        widget.duration > Duration.zero) {
      final progress = pos.inMilliseconds / widget.duration.inMilliseconds;
      final viewportWidth = _scrollController.position.viewportDimension;
      final totalWidth = viewportWidth * _zoomLevel;
      final playheadX = progress * totalWidth;
      final currentScroll = _scrollController.offset;

      final rightLimit = currentScroll + (viewportWidth * 0.70);
      final leftLimit = currentScroll + (viewportWidth * 0.15);
      if (playheadX > rightLimit || playheadX < leftLimit) {
        final targetScroll = (playheadX - (viewportWidth * 0.35))
            .clamp(0.0, _scrollController.position.maxScrollExtent);
        _scrollController.jumpTo(targetScroll);
      }
    }
  }

  @override
  void didUpdateWidget(covariant WaveformWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.positionListenable != widget.positionListenable) {
      oldWidget.positionListenable?.removeListener(_onPositionTick);
      widget.positionListenable?.addListener(_onPositionTick);
    }
    if (widget.position != oldWidget.position) {
      _maybeAutoScroll(widget.position);
    }
  }

  void _setZoomLevel(
    double newZoom, {
    double? centerProgress,
    double? centerLocalX,
    double? containerWidth,
  }) {
    final clampedZoom = newZoom.clamp(1.0, 8.0);
    if (clampedZoom == _zoomLevel) return;

    final width = containerWidth ??
        (_scrollController.hasClients
            ? _scrollController.position.viewportDimension
            : 0.0);

    setState(() {
      _zoomLevel = clampedZoom;
    });

    if (clampedZoom <= 1.0) {
      if (_scrollController.hasClients) {
        _scrollController.jumpTo(0.0);
      }
      return;
    }

    if (width > 0 && centerProgress != null && centerLocalX != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scrollController.hasClients) {
          final newTotalWidth = width * clampedZoom;
          final targetScroll = (centerProgress * newTotalWidth) - centerLocalX;
          final maxScroll = _scrollController.position.maxScrollExtent;
          _scrollController.jumpTo(targetScroll.clamp(0.0, maxScroll));
        }
      });
    }
  }

  double? _dragDownLocalX;

  HoveredEdge? _findEdgeAtLocalX(double localX, double totalWidth) {
    if (widget.duration <= Duration.zero || totalWidth <= 0) return null;
    if (widget.entries.isEmpty || widget.onEntryChanged == null) return null;

    final pxPerMs = totalWidth / widget.duration.inMilliseconds;
    for (final entry in widget.entries) {
      final startX = entry.startMs * pxPerMs;
      final endX = entry.endMs * pxPerMs;
      if ((localX - startX).abs() <= _edgeHitThreshold) {
        return HoveredEdge(entry: entry, edgeType: WaveformEdgeType.start, x: startX);
      }
      if ((localX - endX).abs() <= _edgeHitThreshold) {
        return HoveredEdge(entry: entry, edgeType: WaveformEdgeType.end, x: endX);
      }
    }
    return null;
  }

  void _handleSeekAtLocalX(double localX, double totalWidth) {
    if (widget.duration <= Duration.zero || totalWidth <= 0) return;
    final clampedX = localX.clamp(0.0, totalWidth);
    final progress = clampedX / totalWidth;
    final targetMs = (widget.duration.inMilliseconds * progress).round();
    widget.onSeek(Duration(milliseconds: targetMs));
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    if (widget.peaks.isEmpty) {
      return Container(
        height: widget.height,
        alignment: Alignment.center,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              Icons.graphic_eq_rounded,
              size: 36,
              color: scheme.onSurfaceVariant.withValues(alpha: 0.4),
            ),
            const SizedBox(height: 6),
            Text(
              'player.no_waveform_data'.tr(),
              style: TextStyle(
                fontSize: 12,
                color: scheme.onSurfaceVariant.withValues(alpha: 0.6),
              ),
            ),
          ],
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final containerWidth = constraints.maxWidth;
        final totalWidth = containerWidth * _zoomLevel;

        return Listener(
          onPointerSignal: (pointerSignal) {
            if (pointerSignal is PointerScrollEvent) {
              final isCtrlPressed = HardwareKeyboard.instance.isControlPressed;
              if (isCtrlPressed) {
                final zoomStep = pointerSignal.scrollDelta.dy < 0 ? 0.35 : -0.35;
                final currentScroll = _scrollController.hasClients
                    ? _scrollController.offset
                    : 0.0;
                final localX = pointerSignal.localPosition.dx;
                final mouseWaveformX = currentScroll + localX;
                final progress = totalWidth > 0
                    ? (mouseWaveformX / totalWidth).clamp(0.0, 1.0)
                    : 0.0;

                _setZoomLevel(
                  _zoomLevel + zoomStep,
                  centerProgress: progress,
                  centerLocalX: localX,
                  containerWidth: containerWidth,
                );
              } else if (_zoomLevel > 1.0 && _scrollController.hasClients) {
                final delta = pointerSignal.scrollDelta.dy != 0
                    ? pointerSignal.scrollDelta.dy
                    : pointerSignal.scrollDelta.dx;
                final targetOffset = (_scrollController.offset + delta)
                    .clamp(0.0, _scrollController.position.maxScrollExtent);
                _scrollController.jumpTo(targetOffset);
              }
            }
          },
          child: Stack(
            children: [
              SingleChildScrollView(
                controller: _scrollController,
                scrollDirection: Axis.horizontal,
                physics:
                    (_zoomLevel <= 1.0 || _isDraggingSeek || _isDraggingEdge)
                        ? const NeverScrollableScrollPhysics()
                        : const ClampingScrollPhysics(),
                child: MouseRegion(
                cursor: _isDraggingEdge || _hoveredEdge != null
                    ? SystemMouseCursors.resizeColumn
                    : SystemMouseCursors.click,
                onHover: (event) {
                  if (widget.duration > Duration.zero) {
                    final realX = event.localPosition.dx;
                    final progress = (realX / totalWidth).clamp(0.0, 1.0);
                    final currentHoverMs = (widget.duration.inMilliseconds * progress).toDouble();

                    final foundEdge = !_isDraggingEdge
                        ? _findEdgeAtLocalX(realX, totalWidth)
                        : null;

                    setState(() {
                      _hoverMs = currentHoverMs;
                      _hoveredEdge = foundEdge;
                    });
                  }
                },
                onExit: (_) {
                  if (!_isDraggingEdge) {
                    setState(() {
                      _hoverMs = null;
                      _hoveredEdge = null;
                    });
                  }
                },
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapDown: (details) {
                    final localX = details.localPosition.dx;
                    if (_findEdgeAtLocalX(localX, totalWidth) != null) return;
                    _handleSeekAtLocalX(localX, totalWidth);
                  },
                  onHorizontalDragDown: (details) {
                    _dragDownLocalX = details.localPosition.dx;
                  },
                  onHorizontalDragStart: (details) {
                    final localX = details.localPosition.dx;
                    final checkX = _dragDownLocalX ?? localX;
                    _dragDownLocalX = null;
                    final edgeToDrag = _hoveredEdge ?? _findEdgeAtLocalX(checkX, totalWidth);

                    if (edgeToDrag != null && widget.onEntryChanged != null) {
                      _isDraggingEdge = true;
                      _isDraggingSeek = false;
                      final entry = edgeToDrag.entry;
                      final edgeType = edgeToDrag.edgeType;
                      final initialMs = edgeType == WaveformEdgeType.start
                          ? entry.startMs
                          : entry.endMs;

                      setState(() {
                        _activeDrag = ActiveDragEdge(
                          entry: entry,
                          edgeType: edgeType,
                          initialMs: initialMs,
                          currentMs: initialMs,
                        );
                      });
                    } else {
                      _isDraggingSeek = true;
                      _isDraggingEdge = false;
                      _handleSeekAtLocalX(localX, totalWidth);
                    }
                  },
                  onHorizontalDragUpdate: (details) {
                    final localX = details.localPosition.dx;

                    if (_isDraggingEdge && _activeDrag != null) {
                      final progress = (localX / totalWidth).clamp(0.0, 1.0);
                      final rawMs = (widget.duration.inMilliseconds * progress).round();
                      final entry = _activeDrag!.entry;

                      int clampedMs;
                      if (_activeDrag!.edgeType == WaveformEdgeType.start) {
                        const int minStart = 0;
                        final int maxStart = math.max(0, entry.endMs - 100);
                        clampedMs = rawMs.clamp(minStart, maxStart);
                      } else {
                        final int minEnd = entry.startMs + 100;
                        final int maxEnd = widget.duration.inMilliseconds;
                        clampedMs = rawMs.clamp(minEnd, maxEnd);
                      }

                      setState(() {
                        _activeDrag!.currentMs = clampedMs;
                        _hoverMs = clampedMs.toDouble();
                      });
                    } else if (_isDraggingSeek) {
                      _handleSeekAtLocalX(localX, totalWidth);
                    }
                  },
                  onHorizontalDragEnd: (_) {
                    if (_isDraggingEdge && _activeDrag != null) {
                      final entry = _activeDrag!.entry;
                      final edgeType = _activeDrag!.edgeType;
                      final newMs = _activeDrag!.currentMs;

                      TimingEntry? updated;
                      if (edgeType == WaveformEdgeType.start && newMs != entry.startMs) {
                        updated = entry.copyWith(startMs: newMs);
                      } else if (edgeType == WaveformEdgeType.end && newMs != entry.endMs) {
                        updated = entry.copyWith(endMs: newMs);
                      }

                      if (updated != null) {
                        widget.onEntryChanged?.call(updated);
                      }

                      setState(() {
                        _activeDrag = null;
                        _isDraggingEdge = false;
                        _hoveredEdge = null;
                      });
                    } else {
                      _isDraggingSeek = false;
                    }
                  },
                  onHorizontalDragCancel: () {
                    setState(() {
                      _activeDrag = null;
                      _isDraggingEdge = false;
                      _isDraggingSeek = false;
                      _hoveredEdge = null;
                    });
                  },
                  child: Stack(
                    children: [
                      RepaintBoundary(
                        child: CustomPaint(
                          size: Size(totalWidth, widget.height),
                          painter: WaveformPainter(
                            peaks: widget.peaks,
                            height: widget.height,
                            duration: widget.duration,
                            entries: widget.entries,
                            themeScheme: scheme,
                            hoveredEdge: _hoveredEdge,
                            activeDrag: _activeDrag,
                          ),
                        ),
                      ),
                      RepaintBoundary(
                        child: CustomPaint(
                          size: Size(totalWidth, widget.height),
                          painter: WaveformPlayheadPainter(
                            height: widget.height,
                            position: widget.position,
                            positionListenable: widget.positionListenable,
                            duration: widget.duration,
                            pendingStartMs: widget.pendingStartMs,
                            activeType: widget.activeType,
                            themeScheme: scheme,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // شارة التكبير / التصغير وتتبع الوقت في الزاوية
            Positioned(
              top: 6,
              right: 6,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                decoration: BoxDecoration(
                  color: scheme.surface.withValues(alpha: 0.85),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                      color: scheme.outlineVariant.withValues(alpha: 0.4)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.08),
                      blurRadius: 4,
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_hoverMs != null) ...[
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: Text(
                          TimingEntry.formatTime(_hoverMs!.toInt()),
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: scheme.primary,
                          ),
                        ),
                      ),
                      Container(
                        height: 12,
                        width: 1,
                        color: scheme.outlineVariant.withValues(alpha: 0.5),
                      ),
                    ],
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      iconSize: 14,
                      padding: EdgeInsets.zero,
                      constraints:
                          const BoxConstraints(minWidth: 22, minHeight: 22),
                      tooltip: 'player.zoom_out'.tr(),
                      icon: const Icon(Icons.remove_rounded),
                      onPressed: _zoomLevel <= 1.0
                          ? null
                          : () => _setZoomLevel(_zoomLevel - 0.5),
                    ),
                    Tooltip(
                      message: 'player.zoom_hint'.tr(),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 4, vertical: 2),
                        decoration: BoxDecoration(
                          color: _zoomLevel > 1.0
                              ? scheme.primary.withValues(alpha: 0.12)
                              : null,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          '${_zoomLevel.toStringAsFixed(1)}x',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.bold,
                            color: _zoomLevel > 1.0 ? scheme.primary : null,
                          ),
                        ),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      iconSize: 14,
                      padding: EdgeInsets.zero,
                      constraints:
                          const BoxConstraints(minWidth: 22, minHeight: 22),
                      tooltip: 'player.zoom_in'.tr(),
                      icon: const Icon(Icons.add_rounded),
                      onPressed: _zoomLevel >= 8.0
                          ? null
                          : () => _setZoomLevel(_zoomLevel + 0.5),
                    ),
                    if (_zoomLevel > 1.0) ...[
                      Container(
                        height: 12,
                        width: 1,
                        color: scheme.outlineVariant.withValues(alpha: 0.5),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        iconSize: 13,
                        padding: EdgeInsets.zero,
                        constraints:
                            const BoxConstraints(minWidth: 20, minHeight: 22),
                        tooltip: 'player.reset_zoom'.tr(),
                        icon: const Icon(Icons.restart_alt_rounded),
                        onPressed: () => _setZoomLevel(1.0),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      );
      },
    );
  }
}

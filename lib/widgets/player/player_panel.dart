import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:easy_localization/easy_localization.dart';

import '../../controllers/timing_session.dart';
import '../../models/timing_entry.dart';
import '../../services/waveform_service.dart';
import 'waveform_widget.dart';

class PlayerPanel extends StatelessWidget {
  const PlayerPanel({super.key, required this.session});

  final TimingSession session;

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
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: ListenableBuilder(
          listenable: session,
          builder: (BuildContext context, Widget? _) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                // عداد الوقت الرقمي الاحترافي (Studio Timecode)
                _TimecodeHeader(session: session),
                const SizedBox(height: 6),

                // قسم الموجة الصوتية التفاعلية
                _StudioWaveform(session: session),
                const SizedBox(height: 4),

                // شريط التمرير الدقيق
                _PositionSlider(player: session.player),
                const SizedBox(height: 4),

                // أزرار التحكم والسرعة والتعويض
                _StudioControlsBar(session: session),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _TimecodeHeader extends StatelessWidget {
  const _TimecodeHeader({required this.session});

  final TimingSession session;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return StreamBuilder<Duration>(
      stream: session.player.positionStream,
      builder: (BuildContext context, AsyncSnapshot<Duration> posSnap) {
        return StreamBuilder<Duration?>(
          stream: session.player.durationStream,
          builder: (BuildContext context, AsyncSnapshot<Duration?> durSnap) {
            final int posMs = posSnap.data?.inMilliseconds ?? 0;
            final int durMs = durSnap.data?.inMilliseconds ?? 0;

            return Row(
              children: [
                // العداد الرقمي
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  decoration: BoxDecoration(
                    color: scheme.surface,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.6)),
                  ),
                  child: Directionality(
                    textDirection: ui.TextDirection.ltr,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.timer_outlined, size: 16, color: scheme.primary),
                        const SizedBox(width: 8),
                        Text(
                          TimingEntry.formatTime(posMs),
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: scheme.primary,
                            letterSpacing: 0.5,
                          ),
                        ),
                        Text(
                          ' / ${TimingEntry.formatTime(durMs)}',
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 13,
                            color: Theme.of(context).hintColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const Spacer(),

                // شارة حالة التسجيل الحالية إن وجدت
                if (session.hasPendingStart)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: scheme.errorContainer,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: scheme.error.withValues(alpha: 0.5)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: scheme.error,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'recording.pending_verse'.tr(namedArgs: {'count': session.nextVerse.toString()}),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: scheme.onErrorContainer,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            );
          },
        );
      },
    );
  }
}

class _StudioWaveform extends StatefulWidget {
  const _StudioWaveform({required this.session});

  final TimingSession session;

  @override
  State<_StudioWaveform> createState() => _StudioWaveformState();
}

class _StudioWaveformState extends State<_StudioWaveform> {
  // متتبع محلي للمسار المُولَّد - يحل مشكلة المقارنة بنفس النسخة
  String? _lastGeneratedPath;

  @override
  void initState() {
    super.initState();
    // الاستماع لـ WaveformService لإعادة البناء عند جاهزية الـ peaks
    WaveformService.instance.addListener(_onWaveformChanged);
    _checkAndGenerate();
  }

  @override
  void dispose() {
    WaveformService.instance.removeListener(_onWaveformChanged);
    super.dispose();
  }

  void _onWaveformChanged() {
    if (mounted) setState(() {});
  }

  @override
  void didUpdateWidget(covariant _StudioWaveform oldWidget) {
    super.didUpdateWidget(oldWidget);
    _checkAndGenerate();
  }

  void _checkAndGenerate() {
    final path = widget.session.sourceFilePath;
    if (path == null) return;
    // توليد فقط إذا تغيّر المسار عن المرة الأخيرة
    if (path != _lastGeneratedPath) {
      _lastGeneratedPath = path;
      _generateWaveform(path);
    }
  }

  Future<void> _generateWaveform(String path) async {
    await WaveformService.instance.generateFromFile(path);
  }

  @override
  Widget build(BuildContext context) {
    final isGenerating = WaveformService.instance.isGenerating;
    final isLight = Theme.of(context).brightness == Brightness.light;

    return LayoutBuilder(
      builder: (context, constraints) {
        final waveformHeight = constraints.maxWidth > 500 ? 115.0 : 95.0;

        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              decoration: BoxDecoration(
                color: isLight ? const Color(0xFFF8FAFC) : const Color(0xFF070B13),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isLight ? const Color(0xFFCBD5E1) : const Color(0xFF1F293D),
                ),
              ),
              padding: const EdgeInsets.all(4),
              child: Stack(
                children: [
                  StreamBuilder<Duration>(
                    stream: widget.session.player.positionStream,
                    builder: (context, posSnapshot) {
                      final position = posSnapshot.data ?? widget.session.player.position;
                      final duration = widget.session.player.duration ?? Duration.zero;

                      return WaveformWidget(
                        peaks: WaveformService.instance.peaks,
                        position: position,
                        duration: duration,
                        entries: widget.session.entries,
                        pendingStartMs: widget.session.pendingStartMs,
                        activeType: widget.session.activeType,
                        onSeek: (pos) => widget.session.player.seek(pos),
                        onEntryChanged: (updated) => widget.session.updateEntry(updated),
                        height: waveformHeight,
                      );
                    },
                  ),
                  // مؤشر صغير في الزاوية للتمييز السريع
                  if (isGenerating)
                    const Positioned(
                      top: 8,
                      right: 8,
                      child: SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    ),
                ],
              ),
            ),
            // شريط تقدم خطي أسفل الموجة أثناء التوليد
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              child: isGenerating
                  ? Padding(
                      key: const ValueKey('prog'),
                      padding: const EdgeInsets.only(top: 4),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: const LinearProgressIndicator(minHeight: 3),
                      ),
                    )
                  : const SizedBox(key: ValueKey('empty'), height: 7),
            ),
          ],
        );
      },
    );
  }
}

class _PositionSlider extends StatefulWidget {
  const _PositionSlider({required this.player});

  final AudioPlayer player;

  @override
  State<_PositionSlider> createState() => _PositionSliderState();
}

class _PositionSliderState extends State<_PositionSlider> {
  double? _dragValue;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Duration>(
      stream: widget.player.positionStream,
      builder: (BuildContext context, AsyncSnapshot<Duration> posSnap) {
        return StreamBuilder<Duration?>(
          stream: widget.player.durationStream,
          builder: (BuildContext context, AsyncSnapshot<Duration?> durSnap) {
            final double positionMs =
                (posSnap.data?.inMilliseconds ?? 0).toDouble();
            final double durationMs =
                (durSnap.data?.inMilliseconds ?? 0).toDouble();

            // نمسح قيمة السحب بعدما يلحقها المشغل حتى لا "يرتد" المؤشر.
            if (_dragValue != null &&
                durationMs > 0 &&
                (positionMs - _dragValue!).abs() < 120) {
              _dragValue = null;
            }

            final double maxValue = durationMs > 0 ? durationMs : 1.0;
            final double value =
                (_dragValue ?? positionMs).clamp(0.0, maxValue);

            return SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 4,
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
              ),
              child: Slider(
                value: value,
                max: maxValue,
                onChanged: durationMs > 0
                    ? (double v) => setState(() => _dragValue = v)
                    : null,
                onChangeEnd: (double v) {
                  widget.player.seek(Duration(milliseconds: v.round()));
                },
              ),
            );
          },
        );
      },
    );
  }
}

class _StudioControlsBar extends StatelessWidget {
  const _StudioControlsBar({required this.session});

  final TimingSession session;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.center,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // يسار: التحكم بالسرعة
          _SpeedControl(session: session),
          const SizedBox(width: 10),

          // الوسط: أزرار التشغيل والتقديم/التأخير
          IconButton(
            tooltip: 'keyboard.arrow_down_desc'.tr(),
            visualDensity: VisualDensity.compact,
            onPressed: () => session.seekRelative(-30000),
            icon: const Icon(Icons.replay_30_rounded),
          ),
          IconButton(
            tooltip: 'keyboard.arrow_left_desc'.tr(),
            visualDensity: VisualDensity.compact,
            onPressed: () => session.seekRelative(-5000),
            icon: const Icon(Icons.replay_5_rounded),
          ),
          const SizedBox(width: 4),
          StreamBuilder<PlayerState>(
            stream: session.player.playerStateStream,
            builder: (BuildContext context, AsyncSnapshot<PlayerState> snapshot) {
              final bool playing = snapshot.data?.playing ?? false;
              return FilledButton(
                onPressed: () => session.togglePlayPause(),
                style: FilledButton.styleFrom(
                  shape: const CircleBorder(),
                  padding: const EdgeInsets.all(11),
                  backgroundColor: scheme.primary,
                  foregroundColor: scheme.onPrimary,
                ),
                child: Icon(
                  playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  size: 24,
                ),
              );
            },
          ),
          const SizedBox(width: 4),
          IconButton(
            tooltip: 'keyboard.arrow_right_desc'.tr(),
            visualDensity: VisualDensity.compact,
            onPressed: () => session.seekRelative(5000),
            icon: const Icon(Icons.forward_5_rounded),
          ),
          IconButton(
            tooltip: 'keyboard.arrow_up_desc'.tr(),
            visualDensity: VisualDensity.compact,
            onPressed: () => session.seekRelative(30000),
            icon: const Icon(Icons.forward_30_rounded),
          ),
          const SizedBox(width: 10),

          // يمين: تعويض التأخير + الأدوات السريعة
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            decoration: BoxDecoration(
              color: scheme.surface,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.5)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: 'player.adjust_latency_down'.tr(),
                  onPressed: () => session.adjustLatency(-50),
                  visualDensity: VisualDensity.compact,
                  iconSize: 15,
                  icon: const Icon(Icons.remove_rounded),
                ),
                Tooltip(
                  message: 'player.latency_offset'.tr(),
                  child: Text(
                    '${session.latencyOffsetMs > 0 ? "+" : ""}${session.latencyOffsetMs}ms',
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontWeight: FontWeight.bold,
                      fontSize: 11.5,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'player.adjust_latency_up'.tr(),
                  onPressed: () => session.adjustLatency(50),
                  visualDensity: VisualDensity.compact,
                  iconSize: 15,
                  icon: const Icon(Icons.add_rounded),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),

          IconButton.filledTonal(
            tooltip: 'smart_split.tooltip'.tr(),
            visualDensity: VisualDensity.compact,
            style: IconButton.styleFrom(
              backgroundColor: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: session.hasSource ? () => _showSmartSplitDialog(context, session) : null,
            icon: Icon(Icons.auto_awesome_rounded, size: 17, color: scheme.primary),
          ),
          const SizedBox(width: 4),

          IconButton.outlined(
            tooltip: 'player.replay_last_3s'.tr(),
            visualDensity: VisualDensity.compact,
            style: IconButton.styleFrom(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: session.hasSource ? () => session.replayLastSeconds(3) : null,
            icon: const Icon(Icons.history_rounded, size: 17),
          ),

          if (session.hasPendingStart) ...[
            const SizedBox(width: 4),
            IconButton.outlined(
              tooltip: 'player.replay_from_start'.tr(),
              visualDensity: VisualDensity.compact,
              style: IconButton.styleFrom(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              onPressed: () => session.replayPendingStart(),
              icon: const Icon(Icons.replay_rounded, size: 17),
            ),
          ],
        ],
      ),
    );
  }

  void _showSmartSplitDialog(BuildContext context, TimingSession session) {
    double threshold = 0.12;
    int minSilenceMs = 600;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) {
          final scheme = Theme.of(context).colorScheme;
          return AlertDialog(
            title: Row(
              children: [
                Icon(Icons.auto_awesome_rounded, color: scheme.primary),
                const SizedBox(width: 8),
                Text('smart_split.title'.tr(), style: const TextStyle(fontSize: 16)),
              ],
            ),
            content: SizedBox(
              width: 440,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'smart_split.desc'.tr(),
                    style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
                  ),
                  const SizedBox(height: 16),
                  Text('smart_split.sensitivity'.tr(), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  Slider(
                    value: threshold,
                    min: 0.05,
                    max: 0.25,
                    divisions: 4,
                    label: '${(threshold * 100).toInt()}%',
                    onChanged: (v) => setDialogState(() => threshold = v),
                  ),
                  const SizedBox(height: 10),
                  Text('smart_split.min_silence'.tr(), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  Slider(
                    value: minSilenceMs.toDouble(),
                    min: 400,
                    max: 1500,
                    divisions: 11,
                    label: '${minSilenceMs}ms',
                    onChanged: (v) => setDialogState(() => minSilenceMs = v.round()),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text('common.cancel'.tr()),
              ),
              FilledButton.icon(
                onPressed: () {
                  Navigator.pop(ctx);
                  final count = session.autoGenerateFromDetectedPauses(
                    silenceThreshold: threshold,
                    minSilenceMs: minSilenceMs,
                  );
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        count > 0
                            ? 'smart_split.created_count'.tr(namedArgs: {'count': count.toString()})
                            : 'smart_split.none_detected'.tr(),
                      ),
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                },
                icon: const Icon(Icons.flash_on_rounded, size: 18),
                label: Text('smart_split.apply_btn'.tr()),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _SpeedControl extends StatelessWidget {
  const _SpeedControl({required this.session});

  final TimingSession session;

  void _stepSpeed(double delta) {
    final newSpeed = (session.speed + delta).clamp(0.5, 2.0);
    final rounded = (newSpeed * 100).roundToDouble() / 100;
    session.setSpeed(rounded);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isCustomSpeed = (session.speed - 1.0).abs() > 0.01;

    String formatSpeed(double s) {
      if (s == s.roundToDouble()) return '${s.toInt()}';
      if ((s * 10) % 1 == 0) return s.toStringAsFixed(1);
      return s.toStringAsFixed(2);
    }

    return Container(
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isCustomSpeed
              ? scheme.primary.withValues(alpha: 0.6)
              : scheme.outlineVariant.withValues(alpha: 0.5),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // زر تبطيء السرعة (-0.05x)
          IconButton(
            tooltip: 'player.speed_down'.tr(),
            onPressed: session.speed <= 0.5 ? null : () => _stepSpeed(-0.05),
            visualDensity: VisualDensity.compact,
            iconSize: 15,
            icon: const Icon(Icons.remove_rounded),
          ),

          // قائمة السرعات المنسدلة والعرض المباشر
          PopupMenuButton<double>(
            tooltip: 'player.speed'.tr(),
            initialValue: session.speed,
            onSelected: (double s) => session.setSpeed(s),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.speed_rounded,
                    size: 16,
                    color: isCustomSpeed
                        ? scheme.primary
                        : scheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    '${formatSpeed(session.speed)}x',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.bold,
                      color: isCustomSpeed ? scheme.primary : scheme.onSurface,
                    ),
                  ),
                  const SizedBox(width: 3),
                  Icon(
                    Icons.arrow_drop_down_rounded,
                    size: 16,
                    color: scheme.onSurfaceVariant,
                  ),
                ],
              ),
            ),
            itemBuilder: (context) => TimingSession.speeds.map((double s) {
              final isSelected = (session.speed - s).abs() < 0.01;
              return PopupMenuItem<double>(
                value: s,
                child: Row(
                  children: [
                    Icon(
                      isSelected
                          ? Icons.check_circle_rounded
                          : Icons.radio_button_unchecked_rounded,
                      size: 16,
                      color:
                          isSelected ? scheme.primary : scheme.outlineVariant,
                    ),
                    const SizedBox(width: 10),
                    Text(
                      '${formatSpeed(s)}x',
                      style: TextStyle(
                        fontWeight:
                            isSelected ? FontWeight.bold : FontWeight.normal,
                        color: isSelected ? scheme.primary : null,
                      ),
                    ),
                    if (s == 1.0) ...[
                      const SizedBox(width: 8),
                      Text(
                        '(${'player.normal_speed'.tr().split(' ').first})',
                        style: TextStyle(
                          fontSize: 11,
                          color: scheme.outline,
                        ),
                      ),
                    ],
                  ],
                ),
              );
            }).toList(),
          ),

          // زر تسريع السرعة (+0.05x)
          IconButton(
            tooltip: 'player.speed_up'.tr(),
            onPressed: session.speed >= 2.0 ? null : () => _stepSpeed(0.05),
            visualDensity: VisualDensity.compact,
            iconSize: 15,
            icon: const Icon(Icons.add_rounded),
          ),

          // زر إعادة الضبط السريع للسرعة الطبيعية 1.0x
          if (isCustomSpeed) ...[
            Container(
              height: 16,
              width: 1,
              color: scheme.outlineVariant.withValues(alpha: 0.5),
            ),
            IconButton(
              tooltip: 'player.normal_speed'.tr(),
              onPressed: () => session.setSpeed(1.0),
              visualDensity: VisualDensity.compact,
              iconSize: 15,
              icon: Icon(Icons.refresh_rounded, color: scheme.primary),
            ),
          ],
        ],
      ),
    );
  }
}

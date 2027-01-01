import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../models/timing_entry.dart';

enum WaveformEdgeType { start, end }

class HoveredEdge {
  final TimingEntry entry;
  final WaveformEdgeType edgeType;
  final double x;

  const HoveredEdge({
    required this.entry,
    required this.edgeType,
    required this.x,
  });
}

class ActiveDragEdge {
  final TimingEntry entry;
  final WaveformEdgeType edgeType;
  final int initialMs;
  int currentMs;

  ActiveDragEdge({
    required this.entry,
    required this.edgeType,
    required this.initialMs,
    required this.currentMs,
  });
}

class WaveformPainter extends CustomPainter {
  final List<double> peaks;
  final double height;
  final Duration duration;
  final List<TimingEntry> entries;
  final ColorScheme themeScheme;
  final HoveredEdge? hoveredEdge;
  final ActiveDragEdge? activeDrag;

  WaveformPainter({
    required this.peaks,
    required this.height,
    required this.duration,
    required this.entries,
    required this.themeScheme,
    this.hoveredEdge,
    this.activeDrag,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (peaks.isEmpty) return;

    final double width = size.width;
    final double centerY = height / 2;
    final double maxAmp = height * 0.42;

    final isLight = themeScheme.brightness == Brightness.light;
    final pxPerMs =
        duration > Duration.zero ? width / duration.inMilliseconds : 0.0;

    // 1. رسم خلفيات المقاطع المسجلة أولاً لتكون خلف أعمدة الموجة ولا تطمس تفاصيلها
    if (pxPerMs > 0) {
      for (final entry in entries) {
        final int effectiveStartMs = (activeDrag != null &&
                activeDrag!.entry.id == entry.id &&
                activeDrag!.edgeType == WaveformEdgeType.start)
            ? activeDrag!.currentMs
            : entry.startMs;

        final int effectiveEndMs = (activeDrag != null &&
                activeDrag!.entry.id == entry.id &&
                activeDrag!.edgeType == WaveformEdgeType.end)
            ? activeDrag!.currentMs
            : entry.endMs;

        final startX = effectiveStartMs * pxPerMs;
        final endX = effectiveEndMs * pxPerMs;
        final segWidth = endX - startX;

        if (segWidth < 1) continue;

        final segmentColor = entry.type.colorFor(themeScheme.brightness);
        final rect = Rect.fromLTWH(startX, 0, segWidth, height);
        canvas.drawRect(
          rect,
          Paint()..color = segmentColor.withValues(alpha: isLight ? 0.12 : 0.18),
        );
      }
    }

    // 2. رسم أعمدة الموجة الصوتية فوق الخلفيات لتبقى واضحة بدقة
    final int numBars = peaks.length;
    final double barWidth = width / numBars;
    final double barSpacing = math.max(1.0, barWidth * 0.35);
    final double actualBarWidth = math.max(1.2, barWidth - barSpacing);

    final bgPaint = Paint()
      ..color = themeScheme.primary.withValues(alpha: isLight ? 0.35 : 0.45)
      ..strokeWidth = actualBarWidth
      ..strokeCap = StrokeCap.round;

    for (int i = 0; i < numBars; i++) {
      final x = i * barWidth + (barWidth / 2);
      final amp = peaks[i] * maxAmp;

      canvas.drawLine(
        Offset(x, centerY - amp),
        Offset(x, centerY + amp),
        bgPaint,
      );
    }

    // خط المحور المركزي
    final centerLinePaint = Paint()
      ..color = themeScheme.outlineVariant.withValues(alpha: 0.35)
      ..strokeWidth = 1;
    canvas.drawLine(
        Offset(0, centerY), Offset(width, centerY), centerLinePaint);

    // 3. رسم حواف المقاطع، المقابض، والأرقام المتناوبة لمنع التداخل
    if (pxPerMs > 0) {
      for (final entry in entries) {
        final int effectiveStartMs = (activeDrag != null &&
                activeDrag!.entry.id == entry.id &&
                activeDrag!.edgeType == WaveformEdgeType.start)
            ? activeDrag!.currentMs
            : entry.startMs;

        final int effectiveEndMs = (activeDrag != null &&
                activeDrag!.entry.id == entry.id &&
                activeDrag!.edgeType == WaveformEdgeType.end)
            ? activeDrag!.currentMs
            : entry.endMs;

        final startX = effectiveStartMs * pxPerMs;
        final endX = effectiveEndMs * pxPerMs;
        final segWidth = endX - startX;

        if (segWidth < 1) continue;

        final segmentColor = entry.type.colorFor(themeScheme.brightness);

        // خط علوي مميز للمقطع
        canvas.drawLine(
          Offset(startX, 0),
          Offset(endX, 0),
          Paint()
            ..color = segmentColor
            ..strokeWidth = 3,
        );

        // رسم مقابض وحواف البداية والنهاية
        _drawEdgeHandle(
          canvas: canvas,
          x: startX,
          height: height,
          segmentColor: segmentColor,
          isStart: true,
          isHovered: hoveredEdge != null &&
              hoveredEdge!.entry.id == entry.id &&
              hoveredEdge!.edgeType == WaveformEdgeType.start,
          isDragged: activeDrag != null &&
              activeDrag!.entry.id == entry.id &&
              activeDrag!.edgeType == WaveformEdgeType.start,
        );

        _drawEdgeHandle(
          canvas: canvas,
          x: endX,
          height: height,
          segmentColor: segmentColor,
          isStart: false,
          isHovered: hoveredEdge != null &&
              hoveredEdge!.entry.id == entry.id &&
              hoveredEdge!.edgeType == WaveformEdgeType.end,
          isDragged: activeDrag != null &&
              activeDrag!.entry.id == entry.id &&
              activeDrag!.edgeType == WaveformEdgeType.end,
        );

        // رقم المقطع متناوب رأسياً (Staggered) لمنع تداخل الأرقام عند المقاطع القصيرة
        final isHoveredOrDragged =
            (hoveredEdge != null && hoveredEdge!.entry.id == entry.id) ||
                (activeDrag != null && activeDrag!.entry.id == entry.id);

        if (segWidth >= 14 || isHoveredOrDragged) {
          final isEven = entry.verseNumber % 2 == 0;
          final double labelY = isEven ? 4.0 : 20.0;

          final textPainter = TextPainter(
            text: TextSpan(
              text: '${entry.verseNumber}',
              style: TextStyle(
                color: segmentColor,
                fontSize: 10,
                fontWeight: FontWeight.bold,
              ),
            ),
            textDirection: ui.TextDirection.ltr,
          );
          textPainter.layout();

          // خلفية حبة مريحة للعين لمنع تداخل النص مع خطوط الموجة
          final pillRect = RRect.fromRectAndRadius(
            Rect.fromLTWH(
                startX + 2, labelY, textPainter.width + 5, textPainter.height + 2),
            const Radius.circular(3),
          );
          canvas.drawRRect(
            pillRect,
            Paint()
              ..color = (isLight ? Colors.white : const Color(0xFF070B13))
                  .withValues(alpha: 0.88),
          );
          textPainter.paint(canvas, Offset(startX + 4, labelY + 1));
        }
      }

      // رسم شارة السحب التفاعلي الحي (Floating Badge)
      if (activeDrag != null) {
        final dragX = activeDrag!.currentMs * pxPerMs;
        final deltaMs = activeDrag!.currentMs - activeDrag!.initialMs;
        final deltaSign = deltaMs >= 0 ? '+$deltaMs ms' : '$deltaMs ms';
        final timeFormatted = TimingEntry.formatTime(activeDrag!.currentMs);
        final label = activeDrag!.edgeType == WaveformEdgeType.start
            ? '▶ $timeFormatted  ($deltaSign)'
            : '■ $timeFormatted  ($deltaSign)';

        final textSpan = TextSpan(
          text: label,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 11,
            fontWeight: FontWeight.bold,
            fontFamily: 'monospace',
          ),
        );
        final tp = TextPainter(
          text: textSpan,
          textDirection: ui.TextDirection.ltr,
        );
        tp.layout();

        final badgeW = tp.width + 16;
        final badgeH = tp.height + 8;
        final badgeLeft = (dragX - badgeW / 2)
            .clamp(4.0, math.max(4.0, width - badgeW - 4.0))
            .toDouble();
        final badgeTop = math.max(4.0, (height / 2) - (badgeH / 2));

        final badgeRect = RRect.fromRectAndRadius(
          Rect.fromLTWH(badgeLeft, badgeTop, badgeW, badgeH),
          const Radius.circular(6),
        );

        // خلفية داكنة مع إطار مميز
        canvas.drawRRect(
          badgeRect,
          Paint()..color = const Color(0xFA0F172A),
        );
        canvas.drawRRect(
          badgeRect,
          Paint()
            ..color = themeScheme.primary
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5,
        );

        tp.paint(canvas, Offset(badgeLeft + 8, badgeTop + 4));
      }
    }
  }

  void _drawEdgeHandle({
    required Canvas canvas,
    required double x,
    required double height,
    required Color segmentColor,
    required bool isStart,
    required bool isHovered,
    required bool isDragged,
  }) {
    final double lineWidth = isDragged ? 2.5 : (isHovered ? 2.0 : 1.2);
    final Color lineColor = isDragged
        ? themeScheme.primary
        : (isHovered ? Colors.white : segmentColor.withValues(alpha: 0.8));

    // رسم الخط العمودي
    canvas.drawLine(
      Offset(x, 0),
      Offset(x, height),
      Paint()
        ..color = lineColor
        ..strokeWidth = lineWidth,
    );

    // مقابض تفاعلية علوية وسفلية (DAW Grip Caps)
    final double capW = isHovered || isDragged ? 8.0 : 5.0;
    final double capH = isHovered || isDragged ? 14.0 : 10.0;
    final capColor = isDragged
        ? themeScheme.primary
        : (isHovered ? Colors.white : segmentColor);

    // مقبض علوي
    final topRRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(x, capH / 2), width: capW, height: capH),
      const Radius.circular(2.5),
    );
    canvas.drawRRect(topRRect, Paint()..color = capColor);

    // مقبض سفلي
    final bottomRRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
          center: Offset(x, height - capH / 2), width: capW, height: capH),
      const Radius.circular(2.5),
    );
    canvas.drawRRect(bottomRRect, Paint()..color = capColor);

    // عند التحويم أو السحب: رسم مقبض أوسط إضافي مع شكل هندسي أنيق
    if (isHovered || isDragged) {
      final midRRect = RRect.fromRectAndRadius(
        Rect.fromCenter(
            center: Offset(x, height / 2), width: capW, height: capH * 1.2),
        const Radius.circular(3),
      );
      canvas.drawRRect(midRRect, Paint()..color = capColor);
    }
  }

  @override
  bool shouldRepaint(covariant WaveformPainter oldDelegate) {
    return oldDelegate.duration != duration ||
        oldDelegate.peaks != peaks ||
        oldDelegate.entries != entries ||
        oldDelegate.themeScheme != themeScheme ||
        oldDelegate.hoveredEdge != hoveredEdge ||
        oldDelegate.activeDrag != activeDrag;
  }
}

/// طبقة خفيفة لرسم مؤشر التشغيل والمقطع النشط فقط دون إعادة رسم الموجة الثابتة.
class WaveformPlayheadPainter extends CustomPainter {
  final double height;
  final Duration position;
  final ValueListenable<Duration>? positionListenable;
  final Duration duration;
  final int? pendingStartMs;
  final SegmentType activeType;
  final ColorScheme themeScheme;

  WaveformPlayheadPainter({
    required this.height,
    required this.position,
    this.positionListenable,
    required this.duration,
    required this.pendingStartMs,
    required this.activeType,
    required this.themeScheme,
  }) : super(repaint: positionListenable);

  @override
  void paint(Canvas canvas, Size size) {
    if (duration <= Duration.zero) return;

    final Duration effectivePos = positionListenable?.value ?? position;
    final double width = size.width;
    final double playedRatio =
        (effectivePos.inMilliseconds / duration.inMilliseconds).clamp(0.0, 1.0);
    final double playedX = playedRatio * width;
    final double pxPerMs = width / duration.inMilliseconds;
    final bool isLight = themeScheme.brightness == Brightness.light;

    // تظليل خفيف للجزء الذي تم تشغيله بدلاً من إعادة رسم كل أعمدة الموجة
    if (playedX > 0) {
      canvas.drawRect(
        Rect.fromLTWH(0, 0, playedX, height),
        Paint()
          ..color =
              themeScheme.primary.withValues(alpha: isLight ? 0.08 : 0.12),
      );
      canvas.drawLine(
        Offset(0, height / 2),
        Offset(playedX, height / 2),
        Paint()
          ..color = themeScheme.primary.withValues(alpha: 0.55)
          ..strokeWidth = 1.5,
      );
    }

    // رسم المقطع الجاري تسجيله حالياً (Glowing Active Segment Backdrop)
    if (pendingStartMs != null) {
      final startX = pendingStartMs! * pxPerMs;
      final currentX = effectivePos.inMilliseconds * pxPerMs;
      final liveWidth = math.max(2.0, currentX - startX);
      final liveColor = activeType.colorFor(themeScheme.brightness);

      final rect = Rect.fromLTWH(startX, 0, liveWidth, height);

      final glowShader = ui.Gradient.linear(
        Offset(startX, 0),
        Offset(currentX, 0),
        [
          liveColor.withValues(alpha: isLight ? 0.16 : 0.22),
          liveColor.withValues(alpha: isLight ? 0.38 : 0.48),
        ],
      );
      canvas.drawRect(rect, Paint()..shader = glowShader);

      canvas.drawLine(
        Offset(startX, 0),
        Offset(currentX, 0),
        Paint()
          ..color = liveColor
          ..strokeWidth = 3.5,
      );

      canvas.drawLine(
        Offset(startX, 0),
        Offset(startX, height),
        Paint()
          ..color = liveColor
          ..strokeWidth = 2.5,
      );
      canvas.drawCircle(Offset(startX, 4), 4, Paint()..color = liveColor);

      canvas.drawLine(
        Offset(currentX, 0),
        Offset(currentX, height),
        Paint()
          ..color = liveColor.withValues(alpha: 0.9)
          ..strokeWidth = 2.0,
      );
    }

    // مؤشر التشغيل المتحرك (Playhead Needle)
    final playheadPaint = Paint()
      ..color = Colors.white
      ..strokeWidth = 2.0;

    canvas.drawLine(
      Offset(playedX, 0),
      Offset(playedX, height),
      playheadPaint,
    );

    final pathTop = Path()
      ..moveTo(playedX - 5, 0)
      ..lineTo(playedX + 5, 0)
      ..lineTo(playedX, 7)
      ..close();
    canvas.drawPath(pathTop, Paint()..color = Colors.white);

    final pathBottom = Path()
      ..moveTo(playedX - 5, height)
      ..lineTo(playedX + 5, height)
      ..lineTo(playedX, height - 7)
      ..close();
    canvas.drawPath(pathBottom, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant WaveformPlayheadPainter oldDelegate) {
    return oldDelegate.position != position ||
        oldDelegate.positionListenable != positionListenable ||
        oldDelegate.duration != duration ||
        oldDelegate.pendingStartMs != pendingStartMs ||
        oldDelegate.activeType != activeType ||
        oldDelegate.themeScheme != themeScheme ||
        oldDelegate.height != height;
  }
}

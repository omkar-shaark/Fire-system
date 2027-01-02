import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/models.dart';
import '../shared/theme.dart';

/// A reading on a round dial, like the gauge on the pipe itself. Fills the space
/// it is given.
class DialGauge extends StatelessWidget {
  const DialGauge(this.reading, {super.key});

  final Reading reading;

  @override
  Widget build(BuildContext context) {
    final tones = context.tones;
    final value = reading.value;
    final max = reading.max;
    return MergeSemantics(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (max != null)
            Flexible(
              child: AspectRatio(
                aspectRatio: 1.75,
                child: TweenAnimationBuilder<double>(
                  tween: Tween(end: value == null ? 0 : (value / max).clamp(0, 1).toDouble()),
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 600),
                  curve: Curves.easeOut,
                  builder: (context, fraction, _) => CustomPaint(
                    size: Size.infinite,
                    painter: _DialPainter(
                      fraction: value == null ? null : fraction,
                      max: max,
                      tones: tones,
                      accent: Theme.of(context).colorScheme.primary,
                      textScaler: MediaQuery.textScalerOf(context),
                    ),
                  ),
                ),
              ),
            ),
          if (value == null)
            Text(
              'No reading',
              style: TextStyle(
                color: tones.caution,
                fontSize: 19,
                height: 28 / 19,
                fontWeight: FontWeight.w500,
              ),
            )
          else
            Text.rich(
              TextSpan(
                text: value.toStringAsFixed(1),
                style: const TextStyle(
                  fontSize: 28,
                  height: 1,
                  fontWeight: FontWeight.w600,
                  fontFeatures: tabularFigures,
                ),
                children: [
                  TextSpan(
                    text: ' ${reading.unit}',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w400,
                      color: tones.muted,
                    ),
                  ),
                ],
              ),
            ),
          Text(reading.name, style: TextStyle(color: tones.muted)),
        ],
      ),
    );
  }
}

/// A half-circle scale with a needle. Without a reading there is no needle, so
/// that a missing value cannot be mistaken for zero.
class _DialPainter extends CustomPainter {
  const _DialPainter({
    required this.fraction,
    required this.max,
    required this.tones,
    required this.accent,
    required this.textScaler,
  });

  final double? fraction;
  final double max;
  final Tones tones;
  final Color accent;
  final TextScaler textScaler;

  @override
  void paint(Canvas canvas, Size size) {
    const bottom = 12.0;
    final radius = math.min(size.width / 2 - 4, size.height - bottom - 4);
    if (radius < 24) return;
    final center = Offset(size.width / 2, size.height - bottom);
    final arc = Rect.fromCircle(center: center, radius: radius - 4);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 8
      ..color = tones.line;
    canvas.drawArc(arc, math.pi, math.pi, false, stroke);

    final fraction = this.fraction;
    if (fraction != null) {
      canvas.drawArc(arc, math.pi, math.pi * fraction, false, stroke..color = accent);
    }

    final tick = Paint()
      ..color = tones.muted
      ..strokeWidth = 1.5;
    for (var i = 0; i <= 8; i++) {
      final angle = math.pi + math.pi * i / 8;
      final direction = Offset(math.cos(angle), math.sin(angle));
      final major = i.isEven;
      canvas.drawLine(
        center + direction * (radius - 12),
        center + direction * (radius - (major ? 20 : 16)),
        tick,
      );
      if (major && radius >= 70) {
        final label = TextPainter(
          text: TextSpan(
            text: (max * i / 8).toStringAsFixed(0),
            style: TextStyle(fontFamily: 'Barlow', fontSize: 13, color: tones.muted),
          ),
          textDirection: TextDirection.ltr,
          textScaler: textScaler,
        )..layout();
        final place = center + direction * (radius - 31);
        label
          ..paint(canvas, place - Offset(label.width / 2, label.height / 2 + (i % 8 == 0 ? 4 : 0)))
          ..dispose();
      }
    }

    if (fraction != null) {
      final angle = math.pi + math.pi * fraction;
      final direction = Offset(math.cos(angle), math.sin(angle));
      final side = Offset(-direction.dy, direction.dx) * 3.5;
      final tip = center + direction * (radius >= 70 ? radius - 43 : radius - 22);
      canvas.drawPath(
        Path()
          ..moveTo(center.dx + side.dx, center.dy + side.dy)
          ..lineTo(tip.dx, tip.dy)
          ..lineTo(center.dx - side.dx, center.dy - side.dy)
          ..close(),
        Paint()..color = tones.ink,
      );
    }
    canvas.drawCircle(center, 7, Paint()..color = fraction == null ? tones.line : tones.ink);
  }

  @override
  bool shouldRepaint(_DialPainter old) =>
      old.fraction != fraction ||
      old.max != max ||
      old.tones != tones ||
      old.accent != accent ||
      old.textScaler != textScaler;
}

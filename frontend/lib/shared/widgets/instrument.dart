import 'package:flutter/material.dart';

import '../../core/constants/labels.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/motion.dart';
import '../../core/theme/palette.dart';
import '../models/dashboard.dart';
import '../models/enums.dart';

/// A live reading as a panel instrument: the figure, and below it a tape that
/// slides past a fixed pointer, like an altimeter.
///
/// The tape only magnifies the value. It has no ends and no colored zones,
/// because this site has no approved pressure limits to show.
class Instrument extends StatelessWidget {
  const Instrument({super.key, required this.sensor, required this.color, required this.clock});

  final Sensor sensor;
  final Color color;
  final SiteClock clock;

  /// "Hydrant Upper Zone Pressure" is "Upper zone" inside its own panel.
  String get _label {
    final name = sensor.name.toLowerCase();
    if (name.contains('upper')) return 'Upper zone';
    if (name.contains('lower')) return 'Lower zone';
    if (sensor.metric == MetricType.voltage) return 'Battery voltage';
    return sensor.name;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final reading = sensor.value;
    final value = reading != null && reading.isFinite ? reading : null;
    final label = Row(
      children: [
        if (sensor.metric == MetricType.voltage) ...[
          Icon(Icons.battery_charging_full_rounded, size: 16, color: color),
          const SizedBox(width: 4),
        ],
        Expanded(
          child: Text(
            _label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: p.textSecondary,
              fontSize: 13,
              height: 1.3,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
    return Semantics(
      container: true,
      child:
          value == null
              ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  label,
                  _Figure(text: emDash, unit: '', color: p.textSecondary),
                  Text(
                    sensor.lastValidValue == null
                        ? qualityLabel(sensor.quality)
                        : '${qualityLabel(sensor.quality)}. Was '
                            '${formatValue(sensor.lastValidValue, sensor.unit)} at '
                            '${clock.format(sensor.lastValidAt, 'HH:mm, d MMM')}',
                    style: TextStyle(color: p.warning, fontSize: 12.5, height: 1.35),
                  ),
                ],
              )
              : TweenAnimationBuilder<double>(
                tween: Tween(end: value),
                duration: Motion.of(context, Motion.settle),
                curve: Motion.curve,
                builder:
                    (context, shown, _) => Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        label,
                        _Figure(text: shown.toStringAsFixed(1), unit: sensor.unit, color: p.text),
                        const SizedBox(height: 2),
                        ExcludeSemantics(
                          child: CustomPaint(
                            size: const Size(double.infinity, 26),
                            painter: _TapePainter(
                              value: shown,
                              color: color,
                              tick: p.textSecondary,
                              line: p.border,
                            ),
                          ),
                        ),
                      ],
                    ),
              ),
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure({required this.text, required this.unit, required this.color});

  final String text;
  final String unit;
  final Color color;

  @override
  Widget build(BuildContext context) => Text.rich(
    TextSpan(
      text: text,
      children: [
        if (unit.isNotEmpty)
          TextSpan(
            text: ' $unit',
            style: TextStyle(
              color: context.palette.textSecondary,
              fontSize: 14,
              letterSpacing: 0,
              fontWeight: FontWeight.w500,
            ),
          ),
      ],
    ),
    maxLines: 1,
    style: TextStyle(
      color: color,
      fontSize: 34,
      height: 1.15,
      letterSpacing: -1,
      fontWeight: FontWeight.w600,
      fontFeatures: tabular,
    ),
  );
}

class _TapePainter extends CustomPainter {
  const _TapePainter({
    required this.value,
    required this.color,
    required this.tick,
    required this.line,
  });

  final double value;
  final Color color;
  final Color tick;
  final Color line;

  /// Width of one tenth of a unit, which is the smallest step shown.
  static const _tenth = 7.0;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.width / 2;
    final reach = (center / _tenth).ceil();
    final nearest = (value * 10).round();
    canvas
      ..save()
      ..clipRect(Offset.zero & size)
      ..drawLine(
        const Offset(0, 0.5),
        Offset(size.width, 0.5),
        Paint()
          ..color = line
          ..strokeWidth = 1,
      );
    for (var step = nearest - reach; step <= nearest + reach; step += 1) {
      if (step < 0) continue;
      final x = center + (step - value * 10) * _tenth;
      // Fade towards both ends: the tape goes on.
      final strength = (1 - ((x - center).abs() / center)).clamp(0.0, 1.0);
      final whole = step % 10 == 0;
      final half = step % 5 == 0;
      canvas.drawLine(
        Offset(x, 1),
        Offset(
          x,
          whole
              ? 11
              : half
              ? 8
              : 5,
        ),
        Paint()
          ..color = tick.withValues(alpha: (whole ? 1 : 0.65) * (0.15 + 0.85 * strength))
          ..strokeWidth = whole ? 1.4 : 1,
      );
      if (half) {
        final text = TextPainter(
          textDirection: TextDirection.ltr,
          text: TextSpan(
            text: whole ? '${step ~/ 10}' : (step / 10).toStringAsFixed(1),
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 10.5,
              height: 1,
              fontFeatures: tabular,
              color: tick.withValues(alpha: 0.1 + 0.9 * strength),
            ),
          ),
        )..layout();
        text.paint(canvas, Offset(x - text.width / 2, 14));
        text.dispose();
      }
    }
    canvas
      ..restore()
      ..drawLine(
        Offset(center, 0),
        Offset(center, 13),
        Paint()
          ..color = color
          ..strokeWidth = 2.4
          ..strokeCap = StrokeCap.round,
      )
      ..drawPath(
        Path()
          ..moveTo(center - 5, -3.5)
          ..lineTo(center + 5, -3.5)
          ..lineTo(center, 2.5)
          ..close(),
        Paint()..color = color,
      );
  }

  @override
  bool shouldRepaint(_TapePainter old) =>
      old.value != value || old.color != color || old.tick != tick || old.line != line;
}

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/models.dart';
import 'theme.dart';

/// The lamp beside a pump. Each state differs in shape as well as color, and the
/// impeller turns only while the pump is reported running.
class PumpLamp extends StatefulWidget {
  const PumpLamp(this.state, {super.key, this.size = 40});

  final PumpState state;
  final double size;

  @override
  State<PumpLamp> createState() => _PumpLampState();
}

class _PumpLampState extends State<PumpLamp> with SingleTickerProviderStateMixin {
  late final AnimationController _turn = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _update();
  }

  @override
  void didUpdateWidget(PumpLamp old) {
    super.didUpdateWidget(old);
    if (old.state != widget.state) _update();
  }

  void _update() {
    final turning =
        widget.state == PumpState.running && !MediaQuery.disableAnimationsOf(context);
    if (turning == _turn.isAnimating) return;
    turning ? _turn.repeat() : _turn.stop();
  }

  @override
  void dispose() {
    _turn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tones = context.tones;
    final color = switch (widget.state) {
      PumpState.running => tones.running,
      PumpState.tripped => tones.fault,
      PumpState.stopped || PumpState.unknown => tones.muted,
    };
    // Its own layer, so that turning never repaints the rest of the screen.
    return RepaintBoundary(
      child: CustomPaint(
        size: Size.square(widget.size),
        painter: _LampPainter(_turn, widget.state, color, tones.surface),
      ),
    );
  }
}

class _LampPainter extends CustomPainter {
  _LampPainter(this.turn, this.state, this.color, this.cut) : super(repaint: turn);

  final Animation<double> turn;
  final PumpState state;
  final Color color;
  final Color cut;

  static final Path _blade = Path()
    ..moveTo(0, -3)
    ..cubicTo(1, -9, 6, -14, 12, -12.5)
    ..cubicTo(10, -8, 7, -4, 2.6, -1.5)
    ..close();

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final fill = Paint()..color = color;
    final ring = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    canvas
      ..translate(center.dx, center.dy)
      ..scale(size.width / 44);
    switch (state) {
      case PumpState.running:
        canvas.drawCircle(Offset.zero, 21, fill);
        canvas.rotate(turn.value * 2 * math.pi);
        _impeller(canvas, Paint()..color = cut);
      case PumpState.stopped:
        canvas.drawCircle(Offset.zero, 20, ring);
        _impeller(canvas, fill);
      case PumpState.tripped:
        final sign = Path()
          ..moveTo(0, -18)
          ..lineTo(19, 15)
          ..lineTo(-19, 15)
          ..close();
        canvas
          ..drawPath(sign, fill)
          ..drawPath(
            sign,
            Paint()
              ..color = color
              ..style = PaintingStyle.stroke
              ..strokeWidth = 5
              ..strokeJoin = StrokeJoin.round,
          )
          ..drawRRect(
            RRect.fromLTRBR(-2, -9, 2, 4, const Radius.circular(2)),
            Paint()..color = cut,
          )
          ..drawCircle(const Offset(0, 9.5), 2.4, Paint()..color = cut);
      case PumpState.unknown:
        const dashes = 10;
        for (var i = 0; i < dashes; i++) {
          canvas.drawArc(
            Rect.fromCircle(center: Offset.zero, radius: 20),
            i * 2 * math.pi / dashes,
            math.pi / dashes,
            false,
            ring,
          );
        }
        canvas.drawRRect(RRect.fromLTRBR(-7, -1.5, 7, 1.5, const Radius.circular(1.5)), fill);
    }
  }

  void _impeller(Canvas canvas, Paint paint) {
    for (var i = 0; i < 5; i++) {
      canvas
        ..drawPath(_blade, paint)
        ..rotate(2 * math.pi / 5);
    }
    canvas.drawCircle(Offset.zero, 3.4, paint);
  }

  @override
  bool shouldRepaint(_LampPainter old) =>
      old.state != state || old.color != color || old.cut != cut;
}

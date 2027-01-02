import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/palette.dart';

/// A section through a building: pumps in the basement, a hydrant and a
/// sprinkler riser, and the booster on the terrace. Decoration only, it shows
/// no live state.
class BuildingDiagram extends StatelessWidget {
  const BuildingDiagram({super.key});

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(painter: _BuildingPainter(context.palette), size: Size.infinite),
  );
}

class _BuildingPainter extends CustomPainter {
  const _BuildingPainter(this.p);

  final Palette p;

  static const _floors = 6;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.height < 160 || size.width < 200) return;
    final width = math.min(size.width, size.height * 1.15);
    final unit = size.height / (_floors + 2.6);
    final top = unit * 0.9;
    final ground = top + unit * _floors;
    final base = ground + unit * 1.5;
    final wall =
        Paint()
          ..color = p.border
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2;
    Paint pipe(Color color, [double stroke = 4]) =>
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = stroke;

    // Shell, floors and ground line.
    canvas.drawRect(Rect.fromLTRB(1, top, width, base), Paint()..color = p.surface);
    canvas.drawRect(Rect.fromLTRB(1, top, width, base), wall);
    for (var i = 1; i <= _floors; i += 1) {
      final y = top + unit * i;
      canvas.drawLine(Offset(1, y), Offset(width, y), wall);
    }
    canvas.drawLine(Offset(0, ground), Offset(size.width, ground), wall..strokeWidth = 3);

    final pumpY = base - unit * 0.5;
    final radius = unit * 0.3;
    void pump(double x, Color color) {
      canvas.drawCircle(Offset(x, pumpY), radius, Paint()..color = p.surface);
      canvas.drawCircle(Offset(x, pumpY), radius, pipe(color, 3));
      final blade =
          Path()
            ..moveTo(x - radius * 0.35, pumpY - radius * 0.5)
            ..lineTo(x + radius * 0.55, pumpY)
            ..lineTo(x - radius * 0.35, pumpY + radius * 0.5)
            ..close();
      canvas.drawPath(blade, Paint()..color = color);
    }

    // Hydrant riser with a landing valve on every floor.
    final hydrantX = width * 0.2;
    canvas.drawLine(
      Offset(hydrantX, pumpY - radius),
      Offset(hydrantX, top + unit * 0.45),
      pipe(p.hydrant),
    );
    for (var i = 0; i < _floors; i += 1) {
      final y = top + unit * (i + 0.5);
      canvas.drawLine(Offset(hydrantX, y), Offset(hydrantX + unit * 0.4, y), pipe(p.hydrant));
      canvas.drawCircle(Offset(hydrantX + unit * 0.5, y), unit * 0.1, Paint()..color = p.hydrant);
    }

    // Sprinkler riser with heads under each ceiling.
    final sprinklerX = width * 0.46;
    canvas.drawLine(
      Offset(sprinklerX, pumpY - radius),
      Offset(sprinklerX, top + unit * 0.22),
      pipe(p.sprinkler),
    );
    for (var i = 0; i < _floors; i += 1) {
      final y = top + unit * (i + 0.22);
      canvas.drawLine(Offset(sprinklerX, y), Offset(width * 0.92, y), pipe(p.sprinkler, 3));
      for (final share in const [0.58, 0.69, 0.8, 0.91]) {
        final x = width * share;
        canvas.drawLine(Offset(x, y), Offset(x, y + unit * 0.14), pipe(p.sprinkler, 3));
      }
    }

    // Terrace booster, and the diesel pump set beside the electric ones.
    final box = Rect.fromLTWH(width * 0.1, top - unit * 0.62, width * 0.2, unit * 0.62);
    canvas.drawRect(box, Paint()..color = p.surface);
    canvas.drawRect(box, pipe(p.terrace, 3));
    canvas.drawLine(Offset(hydrantX, top), Offset(hydrantX, top + unit * 0.45), pipe(p.terrace));
    final dieselX = width * 0.74;
    canvas.drawLine(Offset(hydrantX, pumpY), Offset(dieselX, pumpY), pipe(p.border));
    pump(hydrantX, p.hydrant);
    pump(sprinklerX, p.sprinkler);
    pump(dieselX, p.diesel);
  }

  @override
  bool shouldRepaint(_BuildingPainter old) => old.p != p;
}

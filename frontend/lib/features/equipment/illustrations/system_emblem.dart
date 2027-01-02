import 'package:flutter/material.dart';

import '../../../core/theme/palette.dart';
import '../../../shared/models/enums.dart';

/// The mark of a system: a hydrant, a sprinkler head, a roof tank or an
/// engine, in the color of that system.
class SystemEmblem extends StatelessWidget {
  const SystemEmblem({super.key, required this.type, this.size = 40, this.framed = true});

  final GroupType type;
  final double size;

  /// On a tinted tile. Without it only the lines are drawn.
  final bool framed;

  @override
  Widget build(BuildContext context) {
    final color = context.palette.system(type);
    final drawing = CustomPaint(
      size: Size.square(framed ? size * 0.66 : size),
      painter: _EmblemPainter(type, color),
    );
    return ExcludeSemantics(
      child:
          framed
              ? Container(
                width: size,
                height: size,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.13),
                  borderRadius: BorderRadius.circular(size * 0.25),
                  border: Border.all(color: color.withValues(alpha: 0.28)),
                ),
                child: drawing,
              )
              : drawing,
    );
  }
}

class _EmblemPainter extends CustomPainter {
  const _EmblemPainter(this.type, this.color);

  final GroupType type;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 32);
    final line =
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.9
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = color;
    final fill = Paint()..color = color.withValues(alpha: 0.28);
    void part(Path path) =>
        canvas
          ..drawPath(path, fill)
          ..drawPath(path, line);
    void box(double l, double t, double r, double b, [double radius = 1.5]) =>
        part(Path()..addRRect(RRect.fromLTRBR(l, t, r, b, Radius.circular(radius))));
    void stroke(List<Offset> points) => canvas.drawPath(Path()..addPolygon(points, false), line);

    switch (type) {
      case GroupType.hydrant:
        part(
          Path()
            ..moveTo(10, 11)
            ..arcToPoint(const Offset(22, 11), radius: const Radius.circular(6))
            ..close(),
        );
        stroke(const [Offset(16, 5), Offset(16, 2.5)]);
        box(10, 11, 22, 27, 0.5);
        box(5, 14, 10, 20);
        box(22, 14, 27, 20);
        canvas.drawCircle(const Offset(16, 17), 2.8, line);
        stroke(const [Offset(7, 29), Offset(25, 29)]);
      case GroupType.sprinkler:
        box(12.5, 2, 19.5, 8, 1);
        part(
          Path()
            ..moveTo(12.5, 8)
            ..quadraticBezierTo(6.5, 13, 14.5, 18)
            ..lineTo(17.5, 18)
            ..quadraticBezierTo(25.5, 13, 19.5, 8)
            ..close(),
        );
        stroke(const [Offset(16, 8), Offset(16, 18)]);
        stroke(const [Offset(8, 20), Offset(24, 20)]);
        for (final (x, dx) in const [(9.0, -3.5), (13.5, -1.2), (18.5, 1.2), (23.0, 3.5)]) {
          stroke([Offset(x, 24), Offset(x + dx, 29.5)]);
        }
      case GroupType.terraceBooster:
        box(8, 4, 24, 15, 2);
        stroke(const [Offset(8, 9.5), Offset(24, 9.5)]);
        stroke(const [Offset(11, 15), Offset(11, 20)]);
        stroke(const [Offset(21, 15), Offset(21, 20)]);
        stroke(const [Offset(3, 20), Offset(29, 20)]);
        stroke(const [Offset(5.5, 20), Offset(5.5, 29.5)]);
        stroke(const [Offset(26.5, 20), Offset(26.5, 29.5)]);
        stroke(const [Offset(16, 15), Offset(16, 29.5)]);
      case GroupType.diesel:
        box(7, 12, 23, 24, 1.5);
        box(10, 7, 20, 12, 1);
        stroke(const [Offset(17, 7), Offset(17, 3.5), Offset(25, 3.5)]);
        stroke(const [Offset(3, 14), Offset(3, 22)]);
        stroke(const [Offset(3, 18), Offset(7, 18)]);
        canvas.drawCircle(const Offset(25.5, 19), 4, line);
        stroke(const [Offset(11, 16), Offset(11, 20)]);
        stroke(const [Offset(15, 16), Offset(15, 20)]);
        stroke(const [Offset(5, 28), Offset(28, 28)]);
      case GroupType.other:
        canvas
          ..drawCircle(const Offset(16, 16), 11, line)
          ..drawCircle(const Offset(16, 16), 4, line);
        stroke(const [Offset(2, 16), Offset(5, 16)]);
        stroke(const [Offset(27, 16), Offset(30, 16)]);
    }
  }

  @override
  bool shouldRepaint(_EmblemPainter old) => old.type != type || old.color != color;
}

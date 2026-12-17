import 'package:material_ui/material_ui.dart';

void drawSupplies(
  Canvas canvas,
  Offset position,
  double scale, {
  required bool water,
  bool cargo = false,
}) {
  canvas.save();
  canvas.translate(position.dx, position.dy);
  canvas.scale(scale);
  if (!cargo) {
    canvas.drawOval(
      const Rect.fromLTWH(-37, -6, 74, 13),
      Paint()..color = const Color(0x650e2307),
    );
  }
  if (water) {
    final drop = Path()
      ..moveTo(0, -53)
      ..cubicTo(-5, -37, -32, -18, -14, -5)
      ..cubicTo(0, 8, 30, -4, 17, -26)
      ..close();
    canvas.drawPath(
      drop,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = const Color(0xff1c5771),
    );
    canvas.drawPath(
      drop,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xffb5fafa), Color(0xff209be9), Color(0xff8af9ff)],
        ).createShader(drop.getBounds()),
    );
    canvas.drawOval(
      const Rect.fromLTWH(-11, -25, 6, 11),
      Paint()..color = Colors.white,
    );
  } else {
    canvas.drawOval(
      const Rect.fromLTWH(-4, -44, 28, 14),
      Paint()..color = const Color(0xff378335),
    );
    for (final p in [
      const Offset(-12, -14),
      const Offset(12, -14),
      const Offset(0, -30),
    ]) {
      canvas.drawCircle(p, 14, Paint()..color = const Color(0xff6e1725));
      canvas.drawCircle(
        p,
        12.5,
        Paint()
          ..shader = const RadialGradient(
            center: Alignment(-.3, -.4),
            radius: .8,
            colors: [Color(0xffffb7a3), Color(0xfffa4046), Color(0xffa11422)],
          ).createShader(Rect.fromCircle(center: p, radius: 13)),
      );
      canvas.drawCircle(
        p.translate(-4, -5),
        2.6,
        Paint()..color = Colors.white,
      );
    }
  }
  canvas.restore();
}

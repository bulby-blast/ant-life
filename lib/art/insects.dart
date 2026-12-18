import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../game/nest.dart';
import '../game/pose.dart';

import 'ant_model.dart';
import 'camera.dart';
import 'mesh.dart';

void _shell(Canvas canvas, Rect rect, Color color) {
  canvas.drawOval(rect.inflate(1.3), Paint()..color = const Color(0xff3c1c1a));
  canvas.drawOval(
    rect,
    Paint()
      ..shader = RadialGradient(
        center: const Alignment(-.3, -.6),
        radius: .85,
        colors: [
          Color.lerp(color, Colors.white, .55)!,
          color,
          Color.lerp(color, Colors.black, .56)!,
        ],
        stops: const [0, .39, 1],
      ).createShader(rect),
  );
}

/// The origin sits between the feet. Three alternating pairs walk in tripods.
void drawInsect(
  Canvas canvas,
  Offset feet, {
  Species species = Species.weaver,
  Color? visitorColor,
  double scale = 1,
  double phase = 0,
  bool queen = false,
  bool army = false,
  bool right = true,
  bool roach = false,
  bool flash = false,
}) {
  final bull = species == Species.bull;
  final bug = visitorColor != null;
  final color = flash
      ? Colors.white
      : visitorColor ??
            switch (species) {
              Species.weaver => const Color(0xffff9b23),
              Species.bull => const Color(0xffcf4124),
              Species.house => const Color(0xff543733),
            };
  final abdomen = flash
      ? Colors.white
      : visitorColor ??
            switch (species) {
              Species.weaver => const Color(0xff80c831),
              Species.bull => const Color(0xff302831),
              Species.house => const Color(0xff372a2c),
            };
  canvas.save();
  canvas.translate(feet.dx, feet.dy);
  canvas.scale(right ? scale : -scale, scale);
  canvas.drawOval(
    const Rect.fromLTWH(-45, -4, 90, 9),
    Paint()..color = const Color(0x660c0609),
  );
  final ink = Paint()
    ..color = const Color(0xff301912)
    ..strokeWidth = 2.6
    ..strokeCap = StrokeCap.round
    ..style = PaintingStyle.stroke;
  for (var side = 0; side < 2; side++) {
    for (var pair = 0; pair < 3; pair++) {
      final stride = sin(phase + pi * (pair + side));
      final x = (pair - 1) * 27.0 + side * 12 - 5;
      final path = Path()
        ..moveTo(1, -20)
        ..lineTo(x * .74, -28 + side * 6 + stride * 3)
        ..lineTo(x + stride * 6, -max(0, stride) * 6)
        ..relativeLineTo(5, 0);
      canvas.drawPath(path, ink..strokeWidth = 3.3);
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.35
          ..color = color,
      );
    }
  }
  canvas.translate(0, sin(phase * 2) * .9);
  _shell(canvas, const Rect.fromLTWH(-12, -35, 28, 18), color);
  _shell(canvas, const Rect.fromLTWH(-20, -30, 11, 9), color);
  final rear = bug
      ? const Rect.fromLTWH(-47, -47, 65, 33)
      : queen
      ? const Rect.fromLTWH(-55, -45, 41, 33)
      : const Rect.fromLTWH(-49, -40, 33, 26);
  _shell(canvas, rear, abdomen);
  for (var i = 1; i < 4; i++) {
    final x = rear.left + i * rear.width / 4;
    canvas.drawArc(
      Rect.fromCenter(
        center: Offset(x, rear.center.dy),
        width: 13,
        height: rear.height * .86,
      ),
      -1.05,
      2.1,
      false,
      Paint()
        ..color = const Color(0x60332021)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
  }
  canvas.translate(27, -32);
  for (final side in [-1.0, 1.0]) {
    final tip = Offset(
      (roach ? 48 : 29) + side * 14 + sin(phase) * 2,
      roach ? -40 : -25 + side * 6,
    );
    final antenna = Path()
      ..moveTo(6, -6)
      ..lineTo(11 + side * 10, -26)
      ..lineTo(tip.dx, tip.dy);
    canvas.drawPath(antenna, ink..strokeWidth = 1.9);
    canvas.drawCircle(tip, 2.1, Paint()..color = ink.color);
  }
  final jaw = bull && !bug ? 19.0 : 8.0;
  for (final side in [-1.0, 1.0]) {
    final path = Path()
      ..moveTo(10, 3)
      ..lineTo(16 + jaw, 6 + side * 5)
      ..lineTo(18 + jaw, 4)
      ..lineTo(13, 12)
      ..close();
    canvas.drawPath(
      path,
      Paint()..color = bull ? const Color(0xffffb74f) : ink.color,
    );
    canvas.drawPath(path, ink..strokeWidth = 1.5);
  }
  _shell(
    canvas,
    Rect.fromCenter(
      center: Offset.zero,
      width: army || bull ? 34 : 30,
      height: 30,
    ),
    color,
  );
  final eye = Rect.fromCenter(
    center: const Offset(4, -3),
    width: bull ? 15 : 11,
    height: bull ? 17 : 13,
  );
  canvas.drawOval(eye, Paint()..color = const Color(0xff180f14));
  canvas.drawCircle(const Offset(6, -6), 2.6, Paint()..color = Colors.white);
  canvas.drawCircle(const Offset(2, 0), 1.2, Paint()..color = Colors.white54);
  if (!bull && !bug) {
    canvas.drawArc(
      const Rect.fromLTWH(4, 3, 10, 6),
      .4,
      2.5,
      false,
      ink..strokeWidth = 1.6,
    );
  }
  canvas.translate(-4, 2);
  if (queen || army) {
    final crown = Path()
      ..moveTo(-12, -15)
      ..lineTo(-15, -30)
      ..lineTo(-6, -24)
      ..lineTo(-1, -34)
      ..lineTo(5, -24)
      ..lineTo(13, -30)
      ..lineTo(11, -15)
      ..close();
    final shape = queen
        ? crown
        : (Path()
            ..addArc(const Rect.fromLTWH(-23, -24, 44, 26), pi, pi)
            ..close());
    canvas.drawPath(shape, ink..strokeWidth = 3);
    canvas.drawPath(
      shape,
      Paint()
        ..color = queen ? const Color(0xffffcf32) : const Color(0xff95b8cc),
    );
    canvas.drawLine(
      const Offset(-11, -16),
      const Offset(10, -16),
      Paint()
        ..strokeWidth = 3
        ..color = const Color(0xffffeda1),
    );
    if (queen) {
      canvas.drawCircle(
        const Offset(-1, -23),
        3,
        Paint()..color = const Color(0xffee4120),
      );
    }
  }
  canvas.restore();
}

class QueenPortrait extends CustomPainter {
  const QueenPortrait(this.type, {this.closeUp = false});
  final Species type;
  final bool closeUp;
  @override
  void paint(Canvas canvas, Size size) {
    final scale = closeUp ? 1.0 : .78 + (type.scale - 1) * .55;
    final mesh = Mesh(
      Camera(
        size,
        surface.above(6 * scale),
        0,
        .93,
        350,
        focalScale: min(
          type == Species.weaver ? 2.26 : 2.5,
          size.width / size.height * 1.75,
        ),
      ),
    );
    final center = mesh.camera.screen(surface);
    final radius = mesh.camera.focal * scale * .22;
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(.19);
    canvas.scale(1, .36);
    canvas.drawCircle(
      Offset.zero,
      radius,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0x7707120a), Color(0x0007120a)],
        ).createShader(Rect.fromCircle(center: Offset.zero, radius: radius)),
    );
    canvas.restore();
    insect(
      mesh,
      bodyFrame(surface, -.25, false),
      type,
      scale,
      14 * scale,
      caste: Caste.queen,
      walking: false,
      portrait: true,
    );
    mesh.flush(canvas);
  }

  @override
  bool shouldRepaint(QueenPortrait oldDelegate) =>
      type != oldDelegate.type || closeUp != oldDelegate.closeUp;
}

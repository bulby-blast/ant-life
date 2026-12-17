import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../game/colony.dart';
import '../game/nest.dart';

const _dark = Color(0xff331919);
const _amber = Color(0xffffce58);

class Chambers {
  Chambers(this.game, this.sx, this.sy, this.scale);
  final Colony game;
  final double sx, sy, scale;

  Offset point(Spot p) => Offset(p.x * sx, p.y * sy);

  void paint(Canvas canvas) {
    canvas.save();
    final turf = point(surface);
    canvas.clipRect(Rect.fromLTWH(0, turf.dy, 1200 * sx, 700 * sy));
    final rooms = game.capacity;
    final tunnel = Path();
    for (final i in rooms.asMap().keys) {
      final start = point(center(sites[i].parent));
      final excavating = game.digging[i] > 0;
      if (rooms[i] == 0 && !excavating) continue;
      final end = point(rooms[i] > 0 ? center(i) : game.excavation(i));
      tunnel.moveTo(start.dx, start.dy - 12 * scale);
      final middle = (start + end) * .5;
      final offset = Offset.fromDirection(
        (end - start).direction + pi / 2,
        14 * scale,
      );
      tunnel.quadraticBezierTo(
        middle.dx + offset.dx,
        middle.dy + offset.dy - 12 * scale,
        end.dx,
        end.dy - 12 * scale,
      );
    }
    for (final (width, color) in [
      (70.0, const Color(0xffd48a44)),
      (62.0, const Color(0xff512217)),
      (50.0, _dark),
    ]) {
      canvas.drawPath(
        tunnel,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..color = color
          ..strokeWidth = width * scale,
      );
    }
    for (final i in rooms.asMap().keys) {
      if (rooms[i] == 0) continue;
      final spot = point(center(i)).translate(0, -16 * scale);
      final rect = Rect.fromCenter(
        center: spot,
        width: (rooms[i] == 1 ? 174 : 211) * scale,
        height: 125 * scale,
      );
      final chamber = _chamber(rect, i);
      canvas.drawPath(
        chamber,
        Paint()
          ..color = const Color(0xffc67435)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 8 * scale,
      );
      canvas.drawPath(
        chamber,
        Paint()
          ..shader = const RadialGradient(
            center: Alignment(0, .6),
            radius: .8,
            colors: [Color(0xffa35728), Color(0xff5b271c), Color(0xff261319)],
          ).createShader(rect),
      );
      final rand = Random(i);
      for (var k = 0; k < 38; k++) {
        final a = rand.nextDouble() * pi;
        canvas.drawCircle(
          spot + Offset(cos(a) * rect.width * .44, sin(a) * rect.height * .44),
          rand.nextDouble() * 5 * scale,
          Paint()
            ..color = k.isOdd
                ? const Color(0xff69371b)
                : const Color(0xff8e5029),
        );
      }
      _mushrooms(canvas, spot.translate(-rect.width * .37, rect.height * .23));
    }
    if (rooms.first > 0 || game.digging.first > 0) {
      canvas.drawOval(
        Rect.fromCenter(center: turf, width: 65 * scale, height: 12 * scale),
        Paint()..color = _dark,
      );
    }
    canvas.restore();
  }

  Path _chamber(Rect rect, int seed) {
    final rand = Random(seed);
    final points = List.generate(24, (i) {
      final angle = i * pi / 12;
      return rect.center +
          Offset(rect.width * cos(angle), rect.height * sin(angle)) *
              (.47 + rand.nextDouble() * .067);
    });
    final start = (points.first + points.last) / 2;
    final shape = Path()..moveTo(start.dx, start.dy);
    for (var i = 0; i < points.length; i++) {
      final p = points[i];
      final next = (p + points[(i + 1) % points.length]) / 2;
      shape.quadraticBezierTo(p.dx, p.dy, next.dx, next.dy);
    }
    return shape..close();
  }

  void _mushrooms(Canvas canvas, Offset base) {
    for (final i in [0, 1, 2]) {
      final pos = base.translate(i * 7 * scale, i * 4 * scale);
      final cap = pos.translate(0, -(i == 1 ? 17 : 9) * scale);
      canvas.drawLine(
        pos,
        cap,
        Paint()
          ..color = const Color(0xffd88d4c)
          ..strokeWidth = 3 * scale,
      );
      canvas.drawCircle(
        cap,
        12 * scale,
        Paint()..color = const Color(0x29ffb52c),
      );
      canvas.drawOval(
        Rect.fromCenter(
          center: cap,
          width: (i == 1 ? 14 : 9) * scale,
          height: 7 * scale,
        ),
        Paint()..color = _amber,
      );
      canvas.drawCircle(
        cap.translate(-scale, -scale),
        1.7 * scale,
        Paint()..color = const Color(0xfffffad2),
      );
    }
  }
}

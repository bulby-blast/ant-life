import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../game/weaver.dart';

const _cream = Color(0xfffff4cc);
const _gold = Color(0xffffd45b);
const _lime = Color(0xffbeff37);
const _dark = Color(0xff2a1017);

// One dig advances less than the length of the queen.
const _cell = 64.0;
Offset _at(Cell p) => Offset(p.x * _cell, p.y * _cell);

Offset _position(Walker ant, int stride) =>
    Offset.lerp(_at(ant.cell), _at(ant.from), ant.remaining / stride)!;

class WeaverScene extends StatelessWidget {
  const WeaverScene(this.game, this.zoomOut, {super.key});
  final WeaverNest game;
  final bool zoomOut;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      RepaintBoundary(child: CustomPaint(painter: _Terrain(game, zoomOut))),
      CustomPaint(painter: _Ants(game, zoomOut)),
    ],
  );
}

abstract class _Layer extends CustomPainter {
  _Layer(this.game, this.zoomOut)
    : queen = _position(game.queen, WeaverNest.stride);
  final WeaverNest game;
  final bool zoomOut;
  final Offset queen;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = min(size.height / 715, size.width / 735) * (zoomOut ? .5 : 1);
    final view = Rect.fromCenter(
      center: queen,
      width: size.width / scale,
      height: size.height / scale,
    );
    canvas.save();
    canvas.scale(scale);
    canvas.translate(-view.left, -view.top);
    draw(canvas, view);
    canvas.restore();
  }

  void draw(Canvas canvas, Rect view);
}

// Leave the soil and tunnels alone while only ants and eggs are moving.
class _Terrain extends _Layer {
  _Terrain(super.game, super.zoomOut) : count = game.tunnels.length;
  final int count;

  @override
  bool shouldRepaint(_Terrain old) =>
      old.queen != queen || old.count != count || old.zoomOut != zoomOut;

  @override
  void draw(Canvas canvas, Rect view) {
    _land(canvas, view);
    _tunnels(canvas, view.inflate(120));
  }

  void _land(Canvas c, Rect view) {
    const grass = -50.0;
    final paint = Paint();
    if (view.top < grass) {
      c.drawRect(
        view,
        Paint()
          ..shader = ui.Gradient.linear(
            Offset(0, view.top),
            const Offset(0, grass),
            const [Color(0xff57bfc4), Color(0xfffceca1)],
          ),
      );
      for (var layer = 0; layer < 3; layer++) {
        for (var i = view.left ~/ 120 - 2; i < view.right ~/ 120 + 2; i++) {
          final p = Offset(
            i * 120 + layer * 42,
            grass + 48 * layer + 36 * sin(i * 73 + layer),
          );
          c.drawCircle(
            p,
            130,
            paint
              ..color = const [
                Color(0x55a2cc70),
                Color(0xff67ac66),
                Color(0xff387957),
              ][layer],
          );
        }
      }
    }
    c.drawRect(
      Rect.fromLTRB(view.left, max(grass, view.top), view.right, view.bottom),
      Paint()
        ..shader = ui.Gradient.linear(
          const Offset(0, grass),
          const Offset(0, 600),
          const [Color(0xffcf753e), Color(0xff95472f), Color(0xff592939)],
          const [0, .52, 1],
        ),
    );
    final first = (view.left / 100).floor() - 1;
    final last = (view.right / 100).ceil() + 1;
    for (
      var row = max(0, (view.top / 100).floor() - 1);
      row < view.bottom / 100 + 1;
      row++
    ) {
      final seam = Path();
      for (var x = first * 100.0; x <= last * 100; x += 20) {
        final y = 100 * row + 26 * sin(x / 240 + row) + 6 * sin(x / 56) + 17;
        if (x == first * 100) {
          seam.moveTo(x, y);
        } else {
          seam.lineTo(x, y);
        }
      }
      c.drawPath(
        seam,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 30
          ..color = const Color(0x11722a1e),
      );
      for (var x = first; x <= last; x++) {
        final random = Random(x * 337 + row * 91);
        final p = Offset(x * 100.0, row * 100.0);
        for (var n = 0; n < (zoomOut ? 6 : 18); n++) {
          final center =
              p +
              Offset(
                random.nextDouble() * 100 - 50,
                random.nextDouble() * 100 - 50,
              );
          final r = 1 + random.nextDouble() * (n == 0 ? 12 : 3);
          final rect = Rect.fromCenter(
            center: center,
            width: 2.8 * r,
            height: r * 1.6,
          );
          c.drawOval(
            rect,
            paint
              ..color = n.isEven
                  ? const Color(0x442f1018)
                  : const Color(0x3affc57b),
          );
          if (r > 6) {
            c.drawOval(
              rect.shift(const Offset(0, -3)),
              paint..color = const Color(0x55efa673),
            );
          }
        }
        if (row == 0) _grass(c, p.dx, Random(x));
      }
    }
  }

  void _grass(Canvas c, double x, Random random) {
    final brush = Paint();
    for (var i = 0; i < 3; i++) {
      final root = Path()
        ..moveTo(x, -50)
        ..quadraticBezierTo(x + 15, -24, x + 10, -15)
        ..relativeLineTo(
          random.nextDouble() * 66 - 33,
          random.nextDouble() * 70,
        );
      c.drawPath(
        root,
        Paint()
          ..style = PaintingStyle.stroke
          ..color = const Color(0x86904524)
          ..strokeWidth = 3,
      );
    }
    for (var i = 0; i < 10; i++) {
      final dx = x - 50 + i * 10;
      c.drawCircle(
        Offset(dx, -50),
        18 + random.nextDouble() * 7,
        brush..color = const Color(0xff794323),
      );
      c.drawCircle(
        Offset(dx, -60),
        18 + random.nextDouble() * 5,
        brush..color = const Color(0xff50782a),
      );
      c.drawCircle(
        Offset(dx, -68),
        18 + random.nextDouble() * 4,
        brush..color = const Color(0xffa4cd39),
      );
      final blade = Path()
        ..moveTo(dx - 7, -68)
        ..lineTo(
          dx + random.nextDouble() * 34 - 17,
          -86 - random.nextDouble() * 33,
        )
        ..lineTo(dx + 6, -68)
        ..close();
      c.drawPath(
        blade,
        brush
          ..color = i.isEven
              ? const Color(0xffc9e845)
              : const Color(0xff80b837),
      );
    }
    if (random.nextBool()) {
      final p = Offset(x, -115 - random.nextDouble() * 30);
      c.drawLine(
        Offset(x - 5, -80),
        p,
        brush
          ..strokeWidth = 4
          ..color = const Color(0xff53862f),
      );
      for (var i = 0; i < 6; i++) {
        c.drawCircle(
          p + Offset.fromDirection(i * pi / 3, 10),
          7,
          brush..color = _cream,
        );
      }
      c.drawCircle(p, 7, brush..color = _gold);
    }
  }

  void _tunnels(Canvas canvas, Rect view) {
    final path = Path();
    // Look up just the cells on screen, even when the nest is huge.
    for (var y = (view.top / _cell).floor(); y <= view.bottom / _cell; y++) {
      for (var x = (view.left / _cell).floor(); x <= view.right / _cell; x++) {
        final cell = Cell(x, y);
        if (!game.tunnels.contains(cell)) continue;
        final p = _at(cell);
        path.moveTo(p.dx, p.dy);
        path.relativeLineTo(.1, 0);
        final east = game.tunnels.contains(Cell(x + 1, y));
        final south = game.tunnels.contains(Cell(x, y + 1));
        if (east) path.lineTo(p.dx + _cell, p.dy);
        if (south) {
          path.moveTo(p.dx, p.dy);
          path.relativeLineTo(0, _cell);
          if (east && game.tunnels.contains(Cell(x + 1, y + 1))) {
            path.relativeLineTo(_cell, -_cell);
          }
        }
      }
    }
    for (final (width, color) in const [
      (119.0, Color(0xffde8950)),
      (111.0, Color(0xff6b3024)),
      (101.0, Color(0xff2b1219)),
      (85.0, Color(0xff482020)),
    ]) {
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = width
          ..color = color,
      );
    }
  }
}

class _Ants extends _Layer {
  _Ants(super.game, super.zoomOut);

  @override
  bool shouldRepaint(_Ants old) => true;

  @override
  void draw(Canvas canvas, Rect view) {
    final visible = view.inflate(70);
    for (final (i, worker) in game.workers.indexed) {
      final p = _position(worker, WeaverNest.workerStride);
      if (!visible.contains(p)) continue;
      // Let hatchlings peek out beside the queen in a shared cell.
      final spacing = (1 - (p - queen).distance / 80).clamp(0.0, 1.0);
      final offset = Offset.fromDirection(i * 2.4 - 2.45, 34 * spacing);
      _ant(canvas, worker, p + offset, .6);
    }
    _ant(canvas, game.queen, queen, 1);
    canvas.save();
    canvas.translate(queen.dx, queen.dy);
    canvas.rotate(game.queen.facing.index * pi / 2);
    canvas.translate(67 + 3 * sin(game.tick * .14), 0);
    final pointer = Path()
      ..moveTo(-6, -11)
      ..lineTo(10, 0)
      ..lineTo(-6, 11)
      ..close();
    canvas.drawPath(
      pointer,
      Paint()
        ..color = _dark
        ..strokeWidth = 5
        ..style = PaintingStyle.stroke,
    );
    canvas.drawPath(pointer, Paint()..color = _gold);
    canvas.restore();

    final stacks = <Cell, List<Egg>>{};
    for (final egg in game.eggs) {
      final p = _at(egg.cell);
      if (visible.contains(p)) (stacks[egg.cell] ??= []).add(egg);
    }
    for (final stack in stacks.values) {
      final first = stack.first;
      _egg(canvas, _at(first.cell), first.hatchAt - game.tick, stack.length);
    }
    for (final shot in game.shots) {
      final tip = _at(shot.start);
      final axis = _at(shot.direction.delta);
      for (var i = 5; i >= 0; i--) {
        final d = shot.age / Acid.ticksPerCell;
        final p = tip + axis * (.3 + d * .7 - i * .065 + max(0.0, d - 1) * .3);
        canvas.drawCircle(
          p,
          14 - i * 1.7,
          Paint()..color = const Color(0x556fff00),
        );
        canvas.drawCircle(p, 9 - i * 1.3, Paint()..color = _lime);
        if (i.isOdd) {
          canvas.drawCircle(
            p + Offset.fromDirection(i * 2.4, 10),
            3.5,
            Paint()..color = const Color(0xffd08243),
          );
        }
        canvas.drawCircle(
          p - const Offset(2, 3),
          3 - i * .5,
          Paint()..color = _cream,
        );
      }
    }
    for (final burst in game.bursts) {
      final t = (game.tick - burst.born) / burst.duration;
      final center = _at(burst.cell);
      if (burst.kind == BurstKind.soil) {
        _looseSoil(canvas, center, t, burst.particles);
        continue;
      }
      for (var i = 0; i < burst.particles; i++) {
        final color = switch (burst.kind) {
          BurstKind.hatch => i.isEven ? _gold : _cream,
          BurstKind.acid when i.isEven => _lime,
          _ => i % 3 == 0 ? const Color(0xff904328) : const Color(0xfff8a45b),
        };
        final p =
            center +
            Offset.fromDirection(i * 2.4, (40 + 14 * (i % 5)) * t) +
            Offset(0, 96 * t * t - 45 * t);
        canvas.drawCircle(p, (5 + i % 4) * (1 - t), Paint()..color = color);
      }
    }
  }

  void _looseSoil(Canvas canvas, Offset center, double age, int count) {
    final brush = Paint();
    final flight = min(1.0, age * 4);
    final fade = min(1.0, (1 - age) * 5);
    for (var i = 0; i < count; i++) {
      final angle = i * 2 * pi / count + .23;
      final p =
          center +
          Offset.fromDirection(angle, (44 + 7 * (i % 3)) * flight) -
          Offset(0, 115 * flight * (1 - flight));
      final radius = (5 + i % 3) * fade;
      canvas.drawCircle(p, radius * 1.25, brush..color = _dark);
      canvas.drawCircle(
        p,
        radius,
        brush
          ..color = i.isEven
              ? const Color(0xffd88144)
              : const Color(0xfff3ab5e),
      );
      canvas.drawCircle(
        p - Offset(radius * .3, radius * .4),
        radius * .32,
        brush..color = const Color(0xffffd997),
      );
    }
  }

  void _egg(Canvas canvas, Offset p, int left, int count) {
    canvas.save();
    canvas.translate(p.dx - 28, p.dy - 22);
    final t = left / (WeaverNest.hz * WeaverNest.hatchSeconds);
    final oval = Rect.fromCenter(center: Offset.zero, width: 31, height: 41);
    for (var i = min(count - 1, 3); i > 0; i--) {
      final shell = oval.shift(Offset(0, i * 14));
      canvas.drawOval(shell.inflate(2), Paint()..color = _dark);
      canvas.drawOval(shell, Paint()..color = _cream);
    }
    canvas.drawCircle(Offset.zero, 26, Paint()..color = _dark);
    canvas.drawArc(
      const Rect.fromLTWH(-24, -24, 48, 48),
      -pi / 2,
      t * 2 * pi,
      false,
      Paint()
        ..color = _gold
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
    canvas.drawOval(
      oval,
      Paint()
        ..shader = ui.Gradient.linear(
          oval.topLeft,
          oval.bottomRight,
          const [Color(0xffffffff), _cream, Color(0xffedaf59)],
          const [0, .52, 1],
        ),
    );
    final timer = TextPainter(
      textDirection: TextDirection.ltr,
      text: TextSpan(
        text: '${(left / WeaverNest.hz).ceil()}',
        style: const TextStyle(
          fontFamily: 'Nunito',
          fontWeight: FontWeight.w900,
          fontSize: 23,
          color: _dark,
        ),
      ),
    )..layout();
    timer.paint(canvas, Offset(-timer.width / 2, -timer.height / 2));
    timer.dispose();
    canvas.restore();
  }

  void _ant(Canvas c, Walker ant, Offset p, double scale) {
    final phase = game.tick * .48;
    final step = ant.remaining == 0 ? 0.0 : 6 * sin(phase);
    c.save();
    c.translate(p.dx, p.dy);
    c.rotate(ant.facing.index * pi / 2);
    c.scale(scale);
    final line = Paint()
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final limbs = Path();
    for (final sign in [-1.0, 1.0]) {
      for (var i = -1; i <= 1; i++) {
        final swing = sign * (i == 0 ? step : -step);
        limbs.moveTo(i * 5.0, 0);
        limbs.lineTo(i * 17 + swing * .5, sign * 17);
        limbs.lineTo(i * 24 + swing - 4, sign * 29);
        limbs.relativeLineTo(-4, sign * 1);
      }
      limbs.moveTo(23, sign * 6);
      limbs.lineTo(33, sign * (16 + sin(phase * .3)));
      limbs.lineTo(45, sign * (19 + 4 * sin(phase * .3)));
      limbs.moveTo(28, sign * 5);
      limbs.quadraticBezierTo(40, sign * 7, 39, sign * 1);
    }
    c.drawPath(
      limbs,
      line
        ..color = _dark
        ..strokeWidth = 6,
    );
    c.drawPath(
      limbs,
      line
        ..color = const Color(0xffffaf4c)
        ..strokeWidth = 3,
    );
    void body(double x, double w, double h, List<Color> colors) {
      final rect = Rect.fromCenter(center: Offset(x, 0), width: w, height: h);
      c.drawOval(rect.inflate(2), Paint()..color = _dark);
      c.drawOval(
        rect,
        Paint()
          ..shader = ui.Gradient.radial(
            Offset(x + 1, -h * .25),
            h * .82,
            colors,
            const [0, .52, 1],
          ),
      );
      c.drawOval(
        Rect.fromCenter(center: Offset(x, -h * .28), width: w * .32, height: 3),
        Paint()..color = const Color(0x99fffadb),
      );
    }

    const amber = [Color(0xffffe06b), Color(0xfffa9324), Color(0xffb63a14)];
    body(-24, 36, 29, const [
      Color(0xffe7ff83),
      Color(0xff91c934),
      Color(0xff417020),
    ]);
    body(-7, 10, 11, amber);
    body(3, 21, 20, amber);
    body(22, 24, 26, amber);
    for (final sign in [-1.0, 1.0]) {
      c.drawCircle(Offset(24, 9 * sign), 5, Paint()..color = _dark);
      c.drawCircle(Offset(25, 9 * sign - 1), 1.8, Paint()..color = _cream);
    }
    c.restore();
  }
}

import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../game/colony.dart';
import '../game/encounter.dart';
import '../game/nest.dart';
import 'chambers.dart';
import 'insects.dart';
import 'supplies.dart';

enum Order { select, move, dig, carry, aim }

const _amber = Color(0xffffce58);
const _dark = Color(0xff331919);

/// Positions stretch to the viewport. Ants keep their proportions.
class NestScene extends CustomPainter {
  NestScene(this.game, this.selected, this.order, this.aim, this.box);
  final Colony game;
  final Set<Ant> selected;
  final Rect? box;
  final Order order;
  final Spot? aim;
  late double sx, sy, scale;
  Offset point(Spot p) => Offset(p.x * sx, p.y * sy);

  @override
  void paint(Canvas canvas, Size size) {
    sx = size.width / 1200;
    sy = size.height / 700;
    scale = min(sx, sy).clamp(.52, 2.5);
    canvas.clipRect(Offset.zero & size);
    drawSupplies(canvas, point(game.berries), scale, water: false);
    drawSupplies(canvas, point(game.dew), scale, water: true);
    Chambers(game, sx, sy, scale).paint(canvas);
    _enemy(canvas);
    for (final a in [
      ...game.ants.where((a) => !selected.contains(a)),
      ...selected,
    ]) {
      final pos = point(a.at);
      final queen = a.caste == Caste.queen;
      final size = scale * antScale(a, game.species);
      final walking =
          !game.stunned(a) && (a.path.isNotEmpty || a.job != null || !queen);
      if (selected.contains(a)) {
        if (a.job case final job? when job.manual && job.duty == Duty.move) {
          final end = point(job.target!);
          canvas.drawCircle(
            end,
            9 * scale,
            Paint()
              ..color = _amber
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2,
          );
          canvas.drawLine(
            pos,
            end,
            Paint()
              ..color = const Color(0x90ffda61)
              ..strokeWidth = 1.5,
          );
        }
        canvas.drawOval(
          Rect.fromCenter(center: pos, width: 100 * size, height: 17 * size),
          Paint()
            ..style = PaintingStyle.stroke
            ..color = _amber
            ..strokeWidth = 2.5,
        );
        final arrow = pos.translate(0, -(79 + 4 * sin(game.tick / 8)) * size);
        canvas.drawPath(
          Path()
            ..moveTo(arrow.dx - 10 * size, arrow.dy)
            ..relativeLineTo(20 * size, 0)
            ..relativeLineTo(-10 * size, 11 * size)
            ..close(),
          Paint()..color = _amber,
        );
      }
      drawInsect(
        canvas,
        pos,
        species: game.species,
        scale: size,
        queen: queen,
        army: a.caste == Caste.army,
        right: a.right,
        phase: game.tick * (walking ? .44 : .075) + a.id,
      );
      if (game.stunned(a)) {
        _label(canvas, pos.translate(0, -56 * size), '✦ ✦', danger: true);
      }
      if (a.job case final job? when job.loaded && job.egg == null) {
        drawSupplies(
          canvas,
          pos.translate((a.right ? 1 : -1) * 40 * size, -20 * size),
          size * .53,
          water: job.duty == Duty.water,
          cargo: true,
        );
      }
    }
    for (final egg in game.eggs) {
      final slot = game.eggs
          .where((e) => e.room == egg.room)
          .toList()
          .indexOf(egg);
      final carrier = game.ants
          .where((a) => a.job?.egg == egg && a.job!.loaded)
          .firstOrNull;
      final pos = carrier != null
          ? point(carrier.at).translate(0, -46 * scale)
          : point(center(egg.room)).translate((29 + slot * 36) * scale, 0);
      _egg(canvas, pos, egg);
    }
    for (final i in game.digging.asMap().keys.where(
      (i) => game.digging[i] > 0,
    )) {
      final pos = point(game.capacity[i] == 0 ? game.excavation(i) : center(i));
      for (var i = 0; i < 14; i++) {
        final t = (game.tick + i * 13) % 18 / 18;
        canvas.drawCircle(
          pos.translate(
            (i.isEven ? 1 : -1) * t * 52 * scale,
            -sin(t * pi) * i * 2 * scale,
          ),
          3 * scale * (1 - t),
          Paint()..color = _amber,
        );
      }
    }
    if (selected.isNotEmpty) _targets(canvas);
    if (box case final rect?) {
      canvas.drawRect(rect, Paint()..color = const Color(0x44ffdd73));
      canvas.drawRect(
        rect,
        Paint()
          ..color = _amber
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
    if (aim != null) _reticle(canvas, point(aim!));
    for (final shot in game.shots) {
      final pos = point(shot.at);
      canvas.drawCircle(
        pos,
        16 * scale,
        Paint()..color = const Color(0x885cdf44),
      );
      canvas.drawCircle(
        pos,
        9 * scale,
        Paint()..color = const Color(0xffc3ff51),
      );
    }
  }

  void _egg(Canvas canvas, Offset p, Egg e) {
    final rect = Rect.fromCenter(
      center: p,
      width: 23 * scale,
      height: 31 * scale,
    );
    canvas.drawOval(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-.3, -.5),
          radius: .8,
          colors: [
            Colors.white,
            e.id % 5 == 0 ? _amber : const Color(0xffffedcb),
            const Color(0xffad6b2b),
          ],
        ).createShader(rect),
    );
    canvas.drawArc(
      rect.inflate(3),
      -pi / 2,
      2 * pi * (1 - (e.due - game.tick) / Colony.hatchDelay),
      false,
      Paint()
        ..color = _amber
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    _label(canvas, p.translate(0, 33 * scale), '${game.seconds(e.due)}s');
  }

  void _targets(Canvas canvas) {
    for (final i in game.capacity.asMap().keys) {
      final p = point(center(i));
      if ((order == Order.dig ||
              (game.slots == 0 &&
                  game.digging.first == 0 &&
                  order == Order.select)) &&
          game.canDig(i)) {
        final a = point(center(sites[i].parent));
        final count = max(1, (a - p).distance ~/ 14);
        for (var k = i == 0 ? 1 : 4; k < count; k++) {
          canvas.drawCircle(
            Offset.lerp(a, p, k / count)!,
            2.5,
            Paint()..color = _amber,
          );
        }
        final radius = (27 * scale).clamp(22.0, 37.0);
        canvas.drawCircle(
          p,
          radius + 5 + sin(game.tick / 5) * 3,
          Paint()..color = const Color(0x55ffdd60),
        );
        canvas.drawCircle(p, radius, Paint()..color = _amber);
        for (final axis in [const Offset(1, 0), const Offset(0, 1)]) {
          canvas.drawLine(
            p - axis * radius * .43,
            p + axis * radius * .43,
            Paint()
              ..strokeCap = StrokeCap.round
              ..strokeWidth = 5
              ..color = _dark,
          );
        }
      } else if (order == Order.dig && game.capacity[i] > 0) {
        _label(
          canvas,
          p.translate(0, -48 * scale),
          game.capacity[i] == 1 ? '+' : '!',
          danger: game.capacity[i] == 2,
        );
      } else if (order == Order.carry && game.canMoveTo(i)) {
        _label(canvas, p, '↓');
      }
    }
  }

  void _enemy(Canvas canvas) {
    final bug = game.bug;
    if (bug == null) return;
    final pos = point(bug.at);
    final r =
        scale *
        switch (bug.kind) {
          Insect.beetle => .75,
          Insect.scout => .46,
          Insect.raider => .85,
          Insect.roach => 1.38,
        };
    drawInsect(
      canvas,
      pos,
      roach: bug.large,
      species: bug.kind == Insect.raider ? Species.bull : Species.house,
      scale: r,
      right: !bug.fromRight,
      phase: game.tick * .4,
      flash: game.tick - game.flash < 5,
      visitorColor: switch (bug.kind) {
        Insect.roach => const Color(0xff88412b),
        Insect.beetle => const Color(0xff9575c6),
        _ => null,
      },
    );
    final number = bug.kind.minimum;
    final y = max(80.0, pos.dy - 73 * r - 20);
    _label(
      canvas,
      Offset(pos.dx, y),
      '${bug.kind.hostile ? "!  " : ""}${game.inReach}/$number',
      danger: bug.kind.hostile,
    );
    final bar = Rect.fromCenter(
      center: pos.translate(0, -73 * r),
      width: 85 * r,
      height: 9 * r,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(bar.inflate(2), const Radius.circular(6)),
      Paint()..color = _dark,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          bar.left,
          bar.top,
          bar.width * bug.hp / bug.maximum,
          bar.height,
        ),
        const Radius.circular(5),
      ),
      Paint()..color = const Color(0xffff6651),
    );
  }

  void _reticle(Canvas canvas, Offset p) {
    final brush = Paint()
      ..color = const Color(0xffbdff70)
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke;
    canvas.drawCircle(p, 25, brush);
    for (final axis in [const Offset(1, 0), const Offset(0, 1)]) {
      canvas.drawLine(p - axis * 35, p + axis * 35, brush);
    }
  }

  void _label(Canvas canvas, Offset p, String text, {bool danger = false}) {
    final painter = TextPainter(
      textDirection: TextDirection.ltr,
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: Colors.white,
          fontFamily: 'Nunito',
          fontSize: (16 * scale).clamp(13.0, 24.0),
          fontWeight: FontWeight.w900,
        ),
      ),
    )..layout();
    final rect = Rect.fromCenter(
      center: p,
      width: painter.width + 20,
      height: painter.height + 6,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(18)),
      Paint()
        ..color = danger ? const Color(0xffa53224) : const Color(0xe513261d),
    );
    painter.paint(canvas, painter.size.center(Offset.zero) * -1 + p);
    painter.dispose();
  }

  @override
  bool shouldRepaint(NestScene oldDelegate) => true;
}

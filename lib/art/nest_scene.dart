import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../game/colony.dart';
import '../game/encounter.dart';
import '../game/nest.dart';
import '../game/pose.dart';
import 'ant_model.dart';
import 'camera.dart';
import 'chambers.dart';
import 'meadow.dart';
import 'mesh.dart';

enum Order { select, move, dig, carry, aim, attack }

const _gold = Color(0xffffda54);

/// Keep the terrain cached while only the ants and projectiles move.
class WorldView extends StatelessWidget {
  const WorldView({required this.painter, super.key});
  final NestScene painter;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      if (!painter.camera.underground)
        RepaintBoundary(
          child: CustomPaint(painter: _Landscape(painter.camera, painter.game)),
        ),
      CustomPaint(painter: painter),
    ],
  );
}

class _Landscape extends CustomPainter {
  _Landscape(this.camera, this.game)
    : opened = game.openedPods.length,
      entrance = game.capacity.first > 0;
  final Camera camera;
  final Colony game;
  final int opened;
  final bool entrance;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    final mesh = Mesh(camera);
    Meadow(mesh, game).paint(canvas);
    mesh.flush(canvas);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Landscape old) =>
      game != old.game ||
      opened != old.opened ||
      entrance != old.entrance ||
      camera.focus != old.camera.focus ||
      camera.yaw != old.camera.yaw ||
      camera.pitch != old.camera.pitch ||
      camera.distance != old.camera.distance ||
      camera.focal != old.camera.focal;
}

class NestScene extends CustomPainter {
  NestScene(
    this.game,
    this.selected,
    this.order,
    this.aim,
    this.box,
    this.camera, {
    this.digDirection = north,
  });
  final Spot digDirection;
  final Colony game;
  final Set<Ant> selected;
  final Order order;
  final Spot? aim;
  final Rect? box;
  final Camera camera;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    final mesh = Mesh(camera);
    final outside = !camera.underground;
    final targeting = order == Order.attack || order == Order.aim;
    if (!outside) nest(mesh, canvas, game);
    final bases = game.rivals.where(
      (r) =>
          outside &&
          camera.visible(r.at, r.radius + 100) &&
          r.at.distanceTo(camera.focus) < 1650,
    );
    for (final base in bases) {
      _outpost(mesh, base);
    }
    final ants = game.ants
        .where(
          (a) =>
              a != camera.viewer &&
              a.underground == camera.underground &&
              camera.visible(a.at, 100),
        )
        .toList();
    final enemy = outside ? game.bug : null;
    for (final a in ants) {
      final r = modelScale(a, game.species);
      mesh.shadow(a.at, 68 * r, 0x99130c06, onGrass: outside);
      final axis = Spot(cos(a.heading), 0, sin(a.heading));
      final lift = Spray(game.tick - a.sprayTick).lift;
      for (final k in [-35.0 + lift * 14, 0.0, 27.0]) {
        mesh.shadow(
          a.at + axis * (k * r) + const Spot(4, 0, 5) * r,
          34 * r,
          0xad120d09,
          onGrass: outside,
          sides: 12,
        );
      }
      if (selected.contains(a) && (!a.scooping || selected.length > 1)) {
        mesh.disc(a.at, 68 * r, 0xffffdc44, inner: 64 * r, onGrass: outside);
        if (a.job case final job?
            when job.target != null &&
                (a.exploring || job.duty == Duty.move) &&
                a.at.distanceTo(job.target!) > 10 &&
                job.room == a.room) {
          mesh.disc(job.target!, 18, 0xffffdc44, inner: 14, onGrass: outside);
        }
      }
    }
    // Loose soil settles to the new floor as the shaft gets deeper.
    final shaft = ants.where((a) => a.scooping && a.room < 0).firstOrNull;
    final dirt = <(SoilGrain, Spot)>[];
    if (!outside) {
      for (final grain in game.soil) {
        if (!camera.visible(grain.end, 180)) continue;
        var floor = grain.end.y;
        if (shaft != null && grain.end.distanceTo(shaft.at) < 190) {
          floor = shaft.at.y - grain.size * .6;
        }
        final point = grain.at(game.tick, floor: floor);
        dirt.add((grain, point));
        mesh.shadow(
          Spot(point.x, floor + grain.size * .7, point.z),
          grain.size * 1.85,
          0xc01d0c05,
          sides: 8,
        );
      }
    }
    if (enemy != null) mesh.disc(enemy.at, 47, 0x66151808, onGrass: true);
    mesh.flush(canvas);

    for (final (grain, point) in dirt) {
      soilParticle(
        mesh,
        point,
        grain.size,
        rotation: min(12, game.tick - grain.thrown) * .26,
        color: game.tick - grain.thrown < 12 ? 0xffffcf82 : 0xffe4a765,
      );
    }
    for (final a in ants) {
      final r = modelScale(a, game.species);
      final spray = Spray(game.tick - a.sprayTick);
      final scoop = a.scooping && a.job!.scoopTick != 0
          ? Scoop(a.job!.scoopTick)
          : null;
      insect(
        mesh,
        bodyFrame(a.at, a.heading, outside),
        game.species,
        r,
        a.stride,
        caste: a.caste,
        spray: spray,
        scoop: scoop,
        looseSoil: a.job?.scoopsLeft != null,
        walking:
            !game.stunned(a) &&
            spray.age > Spray.release &&
            (scoop == null || scoop.age > Scoop.release) &&
            (a.path.isNotEmpty ||
                (a.exploring
                    ? a.at != a.job!.target
                    : a.job != null || a != game.queen)),
        time: game.tick / 9 + a.id,
        biteAge: game.tick - a.biteTick,
      );
      if (a.job case final job? when job.loaded && job.egg == null) {
        supplies(
          mesh,
          a.at.above(51 * r),
          job.duty == Duty.water,
          size: .52 * r,
        );
      }
    }
    if (enemy != null && camera.visible(enemy.at, 120)) {
      final r = switch (enemy.kind) {
        Insect.beetle => .86,
        Insect.ladybird => .76,
        Insect.spider => 1.15,
        Insect.caterpillar => 1.05,
        Insect.scout => .57,
        Insect.raider => .93,
        Insect.roach => 1.3,
      };
      final facing = enemy.fromRight != (enemy.age > 585) ? pi : 0.0;
      insect(
        mesh,
        bodyFrame(enemy.at, facing, true),
        Species.house,
        r,
        min(195, (enemy.age - 390).abs()) * 3.3,
        visitor: enemy.kind,
        flash: game.tick - game.flash < 5,
        time: game.tick / 9,
      );
    }
    if (!outside) {
      _eggs(mesh);
      if (game.meetingRoom case final room?) {
        final hub = game.center(room);
        for (final (i, visitor) in game.visitors.values.indexed) {
          final angle = 2 * pi * i / game.visitors.length + game.tick / 140;
          final feet = hub + Spot(48 * cos(angle), 0, 48 * sin(angle));
          if (!camera.visible(feet, 75)) continue;
          mesh.disc(feet, 32, 0xff74ffc0, inner: 29);
          insect(
            mesh,
            bodyFrame(feet, angle + pi / 2, false),
            visitor.species,
            visitor.species.scale * .61,
            game.tick * .34,
            time: game.tick / 9,
          );
        }
      }
      if (game.invasion case final wave?) {
        for (final raider in wave.squad) {
          if (!camera.visible(raider.at, 100)) continue;
          mesh.disc(raider.at, 46, 0xffff4126, inner: 41);
          insect(
            mesh,
            bodyFrame(raider.at, raider.heading, false),
            Species.bull,
            .72,
            raider.stride,
            visitor: Insect.raider,
            caste: Caste.army,
            time: game.tick / 8,
            biteAge: game.tick - raider.biteTick,
          );
        }
      }
      if (camera.viewer == null &&
          order == Order.select &&
          selected.isNotEmpty &&
          selected.first.room >= 0 &&
          !selected.first.scooping) {
        final lead = selected.first;
        final at = game.passage(lead) != null
            ? lead.at
            : game.center(lead.room);
        final p = at.above(40) + digDirection * 119;
        final mid = p + digDirection * 36;
        mesh.rod(p, mid, 5, 5, 0xffffda54);
        mesh.rod(mid, mid + digDirection * 29, 15, 0, 0xffffda54);
      }
    }
    for (final shot in game.shots) {
      if (shot.age < 0) continue;
      if (shot.age < Shot.flight) {
        // Stretch the jet into a thin stream and a string of smaller drops.
        for (var j = 0; j < 7; j++) {
          final age = shot.age - j * .38;
          if (age < 0) break;
          final point = shot.position(age);
          final r = j == 0 ? 7.0 : 4.5 - j * .52;
          if (j < 4 && age >= .38) {
            mesh.rod(
              point,
              shot.position(age - .38),
              r * .7,
              r * .4,
              0xffaeda29,
            );
          }
          mesh.oval(Frame(point), r, r, r, 0xffbdff34, sides: 10, gloss: 165);
        }
      } else {
        final t = (shot.age - Shot.flight) / Shot.splash;
        for (var i = 0; i < 9; i++) {
          final d = Spot(cos(i * 2.4), 0, sin(i * 2.4));
          final p = shot.target + d * (56 * t) + up * (sin(t * pi) * 35);
          final r = 8 * (1 - t);
          mesh.oval(Frame(p), r, r, r, 0xffb7ff27, sides: 6);
        }
      }
    }
    mesh.flush(canvas);

    if (camera.viewer != null) {
      mandibles(mesh, game.species);
      feelers(mesh, game.tick);
      mesh.flush(canvas);
    }

    // Keep the active ant in the pool of light and let the edges recede.
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = RadialGradient(
          radius: .65 * size.longestSide / size.shortestSide,
          colors: [
            Colors.transparent,
            Color(outside ? 0x50132712 : 0x92120704),
          ],
          stops: const [.38, 1],
        ).createShader(Offset.zero & size),
    );
    for (final a in ants) {
      if (a.defeated) {
        _label(
          canvas,
          a.at.above(82),
          'Resting ${game.seconds(a.stunnedUntil)}s',
        );
      } else {
        if (a.hp < a.maximum) {
          _lifeBar(canvas, a, 84 * modelScale(a, game.species));
        }
        if (game.stunned(a)) _label(canvas, a.at.above(112), 'Dizzy');
      }
    }
    if (outside) {
      if (camera.pitch < pi / 2) {
        for (final base in bases) {
          // Keep distant patrols from covering the nearest hill's name.
          final nearby = base.at.distanceTo(camera.focus) < 1000;
          if (!base.captured && targeting && nearby) {
            _target(canvas, base.at.above(42));
            if (order == Order.attack) {
              for (final guard in base.defenders) {
                if (!guard.defeated && camera.visible(guard.at, 60)) {
                  _target(canvas, guard.at.above(18), radius: 16);
                }
              }
            }
          }
          for (final guard in base.defenders) {
            if (guard.defeated || !camera.visible(guard.at, 70)) continue;
            if (guard.hp < guard.maximum || targeting) {
              _lifeBar(canvas, guard, 48);
            }
            if (game.stunned(guard)) {
              _label(canvas, guard.at.above(77), 'Dizzy');
            }
          }
          if (camera.viewer != null && !targeting) continue;
          final label = camera.screen(base.flag.above(21));
          if (!camera.fitsHillLabel(label)) continue;
          final status = base.alert
              ? 'Attacking!'
              : 'Digging ${base.digPercent}%';
          _label(
            canvas,
            base.flag.above(21),
            base.captured
                ? '${base.name}  •  Yours'
                : '${base.name}  •  ${base.hp} HP  •  $status',
            hostile: base.alert,
          );
        }
      }
      if (enemy != null && camera.visible(enemy.at, 100)) {
        _label(
          canvas,
          enemy.at.above(enemy.large ? 101 : 74),
          '${enemy.name}   ${enemy.hp}/${enemy.maximum} HP',
        );
        if (targeting) _target(canvas, enemy.at.above(22));
      }
      if (targeting) {
        for (final (x, z) in camera.pods) {
          if (!game.openedPods.contains((x, z))) {
            _target(canvas, podCenter(x, z));
          }
        }
      }
    } else {
      if (game.invasion case final wave?) {
        final entry = game.center(wave.entry).above(128);
        if (camera.visible(entry, 40)) {
          _label(
            canvas,
            entry,
            '${game.rivals[wave.source].name} raid  •  ${wave.squad.length} left',
            hostile: true,
          );
        }
        for (final a in wave.squad) {
          if (!camera.visible(a.at, 65)) continue;
          _lifeBar(canvas, a, 60);
          if (targeting) _target(canvas, a.at.above(18));
        }
      }
      for (final rival in game.rivals.where((n) => !n.captured)) {
        final p = rival.digTip.above(92);
        if (camera.viewer == null &&
            camera.visible(p, 40) &&
            order == Order.select &&
            selected.firstOrNull?.scooping != true &&
            p.distanceTo(camera.focus) < 1100) {
          _label(
            canvas,
            p,
            '${rival.name} digging  ${rival.digPercent}%',
            hostile: true,
          );
        }
      }
      for (final nest in game.rivals.where((n) => n.captured)) {
        final p = game.center(nest.room!).above(120);
        if (camera.visible(p, 50)) _label(canvas, p, nest.name);
      }
      for (final (i, site) in game.sites.indexed) {
        if (!camera.visible(site.at, 130)) continue;
        if (order == Order.dig && (game.canDig(i) || game.capacity[i] > 0)) {
          _label(canvas, site.at, '+', button: true);
        } else if (order == Order.carry && game.canMoveTo(i)) {
          _label(canvas, site.at, '↓', button: true);
        } else if (order == Order.select) {
          if (i == game.meetingRoom && camera.viewer == null) {
            final visitors = game.visitors.values.map((v) => v.name);
            _label(
              canvas,
              site.at.above(130),
              visitors.isEmpty
                  ? 'Meeting chamber'
                  : visitors.take(3).join(' + '),
            );
          }
          final eggs = game.eggs.where((e) => e.room == i);
          if (eggs.isNotEmpty) {
            _label(
              canvas,
              site.at.above(82),
              '×${eggs.length}   ${game.seconds(eggs.first.due)}s',
            );
          }
        }
      }
    }
    // Aiming at the surface can put the shooter under the camera's ground.
    // Show the lead ant side-on so the player can still see the shot.
    if (camera.viewer == null &&
        order == Order.aim &&
        selected.isNotEmpty &&
        !ants.contains(selected.first)) {
      _shooter(canvas, size, selected.first);
    }
    if (aim != null) _target(canvas, aim!);
    if (box case final rect?) {
      canvas.drawRect(rect, Paint()..color = const Color(0x55ffde58));
      canvas.drawRect(
        rect,
        Paint()
          ..color = _gold
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
    canvas.restore();
  }

  void _shooter(Canvas canvas, Size size, Ant ant) {
    final radius = min(85.0, (size.height - 410) / 2);
    if (radius < 42) return;
    canvas.save();
    canvas.translate(16, 137);
    final center = Offset(radius, radius);
    canvas.drawCircle(center, radius, Paint()..color = _gold);
    canvas.drawCircle(
      center,
      radius - 3,
      Paint()..color = const Color(0xff532f20),
    );
    canvas.clipPath(
      Path()..addOval(Rect.fromCircle(center: center, radius: radius - 3)),
    );
    final scale = modelScale(ant, game.species);
    final mesh = Mesh(
      Camera(
        Size.square(2 * radius),
        ant.at.above(34 * scale),
        -ant.heading,
        .26,
        174 * scale,
        underground: true,
      ),
    );
    mesh.disc(ant.at, 115 * scale, 0xff935531);
    mesh.disc(ant.at.above(1), 55 * scale, 0x771e120b);
    mesh.flush(canvas);
    insect(
      mesh,
      bodyFrame(ant.at, ant.heading, !ant.underground),
      game.species,
      scale,
      ant.stride,
      caste: ant.caste,
      walking: false,
      time: game.tick / 9 + ant.id,
      spray: Spray(game.tick - ant.sprayTick),
    );
    for (final shot in game.shots) {
      if (shot.age >= 0 &&
          shot.age < Shot.flight &&
          mesh.camera.visible(shot.position(shot.age), 10)) {
        mesh.oval(Frame(shot.position(shot.age)), 7, 7, 7, 0xffbdff34);
      }
    }
    mesh.flush(canvas);
    canvas.restore();
  }

  void _outpost(Mesh mesh, Rival base) {
    final p = base.at;
    final color = base.captured ? 0xff4bd37c : 0xffed3c2c;
    final radius = base.captured ? 100.0 : base.radius;
    mesh.disc(
      p,
      radius,
      color,
      inner: radius - (base.alert ? 10 : 5),
      onGrass: true,
      sides: 56,
    );
    // Loose grains around the entrance follow the hillside.
    mesh.rod(p.above(-11), p.above(37), 70, 28, 0xff97542e, sides: 18);
    mesh.oval(Frame(p.above(37)), 24, 4, 24, 0xff261913);
    if (p.distanceTo(camera.focus) < 850) {
      final rand = Random(base.queenId);
      for (var i = 0; i < 74; i++) {
        final angle = i * 2.4;
        final r = 27 + rand.nextDouble() * 58;
        final soil = ground(p.x + cos(angle) * r, p.z + sin(angle) * r);
        final y = min(soil.y, p.y - 37 + (r - 27) * .93);
        final size = 2.5 + rand.nextDouble() * 6;
        mesh.oval(
          Frame(Spot(soil.x, y, soil.z)),
          size,
          size * .8,
          size * 1.15,
          [0xffad6237, 0xff743b25, 0xffce8443][i % 3],
          sides: 5,
          gloss: 0,
        );
      }
    }
    final pole = p - camera.right * 26;
    mesh.rod(pole, pole.above(108), 3, 2, 0xff67351c);
    mesh.tri(
      mesh.vertex(pole.above(106), color),
      mesh.vertex(pole.above(70), color),
      mesh.vertex(pole.above(88) + camera.right * 58, color),
    );
    if (base.captured) return;
    for (final guard in base.defenders) {
      if (guard.defeated || !camera.visible(guard.at, 70)) continue;
      mesh.disc(guard.at, 30, 0x52160905, onGrass: true, sides: 14);
      if (base.alert && !game.stunned(guard)) {
        mesh.disc(guard.at, 38, color, inner: 35, onGrass: true);
      }
      insect(
        mesh,
        bodyFrame(guard.at, guard.heading, true),
        Species.bull,
        .55,
        guard.stride,
        visitor: Insect.raider,
        walking: !game.stunned(guard),
        biteAge: game.tick - guard.biteTick,
        time: game.tick / 9,
      );
    }
  }

  void _eggs(Mesh mesh) {
    final counts = <int, int>{};
    for (final egg in game.eggs) {
      final carrier = game.ants
          .where((a) => a.job?.egg == egg && a.job!.loaded)
          .firstOrNull;
      final i = counts.update(egg.room, (n) => n + 1, ifAbsent: () => 0);
      final angle = i * 2.4, radius = 10 * sqrt(i);
      final p =
          carrier?.at.above(42) ??
          game.center(egg.room) +
              Spot(
                47 + cos(angle) * radius,
                -13 - (i ~/ 7) * 12,
                sin(angle) * radius,
              );
      mesh.oval(
        Frame(p),
        10,
        15,
        10,
        egg.id % 5 == 0 ? 0xffffb515 : 0xffffefd2,
        sides: 10,
      );
    }
  }

  void _lifeBar(Canvas canvas, Ant ant, double height) {
    final p = camera.screen(ant.at.above(height));
    final fraction = ant.hp / ant.maximum;
    final track = Rect.fromCenter(center: p, width: 42, height: 6);
    const corner = Radius.circular(4);
    canvas.drawRRect(
      RRect.fromRectAndRadius(track.inflate(1.5), corner),
      Paint()..color = const Color(0xe6101918),
    );
    final color = ant.acidHits.isNotEmpty
        ? const Color(0xffc7ff38)
        : fraction <= .3
        ? const Color(0xffff6256)
        : fraction <= .6
        ? _gold
        : const Color(0xff65e9a6);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          track.left,
          track.top,
          track.width * fraction,
          track.height,
        ),
        corner,
      ),
      Paint()..color = color,
    );
  }

  void _label(
    Canvas canvas,
    Spot p,
    String text, {
    bool button = false,
    bool hostile = false,
  }) {
    final pos = camera.screen(p);
    final painter = TextPainter(
      textDirection: TextDirection.ltr,
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamily: 'Nunito',
          fontSize: button ? 26 : 15,
          fontWeight: FontWeight.w900,
          color: button ? const Color(0xff3f250b) : Colors.white,
        ),
      ),
    )..layout();
    final rect = Rect.fromCenter(
      center: pos,
      width: button ? 46 : painter.width + 20,
      height: button ? 46 : 29,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(24)),
      Paint()
        ..color = button
            ? _gold
            : hostile
            ? const Color(0xf28a2619)
            : const Color(0xe2172e20),
    );
    painter.paint(canvas, pos - painter.size.center(Offset.zero));
    painter.dispose();
  }

  void _target(Canvas canvas, Spot p, {double radius = 26}) {
    final pos = camera.screen(p);
    final paint = Paint()
      ..color = order == Order.attack
          ? const Color(0xffffd54e)
          : const Color(0xffd5ff54)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5;
    canvas.drawCircle(pos, radius, paint);
    for (var i = 0; i < 4; i++) {
      final d = Offset.fromDirection(i * pi / 2);
      canvas.drawLine(pos + d * (radius - 5), pos + d * (radius + 7), paint);
    }
  }

  @override
  bool shouldRepaint(NestScene oldDelegate) => true;
}

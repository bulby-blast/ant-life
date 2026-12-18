import 'dart:math';
import 'dart:ui';

import '../game/colony.dart';
import '../game/nest.dart';
import '../game/pose.dart';
import 'ant_model.dart';
import 'mesh.dart';

/// Open-topped rooms let the player look into the nest from any angle.
void nest(Mesh mesh, Canvas canvas, Colony game) {
  final size = mesh.camera.size;
  canvas.drawRect(
    Offset.zero & size,
    Paint()
      ..shader = Gradient.radial(
        size.center(Offset.zero),
        size.longestSide * .72,
        const [Color(0xff69331d), Color(0xff311a1c), Color(0xff110e18)],
        const [0, .55, 1],
      ),
  );
  _soil(mesh);
  mesh.flush(canvas);
  for (final rival in game.rivals.where((r) => !r.captured)) {
    _enemyTunnels(mesh, canvas, rival, game.tick);
  }
  if (game.invasion case final wave?) {
    final origin = game.rivals[wave.source].tunnels.first.at;
    final destination = game.center(wave.entry);
    final progress = ((game.tick - wave.start) / Invasion.warning).clamp(
      0.0,
      1.0,
    );
    final end = origin + (destination - origin) * progress;
    final span = end - origin;
    final pieces = (span.magnitude / 120).ceil();
    for (var i = 0; i < pieces; i++) {
      final a = origin + span * (i / pieces);
      final b = origin + span * ((i + 1) / pieces);
      if (!mesh.camera.visible(a, 155)) continue;
      mesh.rod(a, b, 32, 32, 0xffa9351c);
      mesh.rod(a.above(22), b.above(22), 16, 16, 0xff4c221a);
    }
    mesh.disc(
      destination,
      126,
      0xffff643b,
      inner: 119 + 3 * sin(game.tick / 5),
    );
  }
  mesh.flush(canvas);
  final doorways = <int, List<Spot>>{};
  for (final (i, room) in game.sites.indexed) {
    if (game.capacity[i] == 0 && game.digging[i] == 0) continue;
    final start = game.center(room.parent);
    final end = game.capacity[i] == 0 ? game.excavation(i) : room.at;
    final axis = end - start;
    if (!mesh.camera.visible(start + axis * .5, axis.magnitude * .5 + 50)) {
      continue;
    }
    if (i != 0) {
      final direction = Spot(axis.x, 0, axis.z).unit;
      (doorways[room.parent] ??= []).add(direction);
      (doorways[i] ??= []).add(direction * -1);
    }
    final side = i == 0 ? east : axis.cross(up).unit;
    final rim = i == 0 ? north : up;
    for (var s = 0; s < 12; s++) {
      final a = start + axis * (s / 12), b = start + axis * ((s + 1) / 12);
      for (var j = 0; j < 6; j++) {
        Spot edge(Spot p, int k) {
          final angle = pi * k / 6;
          return p + side * (cos(angle) * 38) + rim * (28 - 28 * sin(angle));
        }

        final color = [
          0xffe1984b,
          0xffaa572e,
          0xff743628,
          0xff753626,
          0xffa95a2d,
          0xffea9a50,
        ][j];
        final p = mesh.vertex(edge(a, j), color);
        final q = mesh.vertex(edge(a, j + 1), color);
        final r = mesh.vertex(edge(b, j), color);
        final t = mesh.vertex(edge(b, j + 1), color);
        mesh.tri(p, q, r);
        mesh.tri(r, q, t);
      }
    }
  }
  mesh.flush(canvas);
  for (final (i, room) in game.sites.indexed) {
    if (game.capacity[i] == 0 || !mesh.camera.visible(room.at, 140)) continue;
    final radius = game.capacity[i] == 1 ? 100.0 : 117.0;
    final p = room.at;
    final rand = Random(game.seed + i);
    for (var j = 0; j < 32; j++) {
      final a = j * pi / 16, b = (j + 1) * pi / 16;
      final u = Spot(cos(a), 0, sin(a)), v = Spot(cos(b), 0, sin(b));
      final edge = radius * (.96 + rand.nextDouble() * .08);
      final foot = mesh.vertex(p + u * radius, 0xff753823);
      final next = mesh.vertex(p + v * radius, 0xff753823);
      mesh.tri(mesh.vertex(p, 0xffc4773d), foot, next);
      if (doorways[i]?.any((d) => d.dot(u) > .92) ?? false) continue;
      final outer = mesh.vertex(p + u * radius + up * 30, 0xffffaf54);
      final last = mesh.vertex(p + v * radius + up * 30, 0xffe78739);
      mesh.tri(foot, next, outer);
      mesh.tri(next, outer, last);
      mesh.oval(
        Frame(p + u * edge + up * 26),
        12,
        10 + rand.nextDouble() * 7,
        12,
        j % 3 == 0 ? 0xffa55736 : 0xffca763c,
        sides: 6,
        gloss: 0,
      );
      if (j % 8 == 1) {
        final base = p + u * (radius - 12);
        mesh.rod(base, base.above(42), 3, 2, 0xfff5c17a);
        mesh.oval(Frame(base.above(42)), 10, 8, 10, 0xffffbb2f, sides: 8);
      }
    }
  }
  mesh.flush(canvas);
  // The cutaway reveals the bottom of the shaft as the digger descends.
  for (final ant in game.ants) {
    if (ant.room < 0 && ant.scooping && mesh.camera.visible(ant.at, 170)) {
      _shaft(mesh, ant.at, game.seed);
    }
  }
  mesh.flush(canvas);
  // A bank of loose, matte grains surrounds the one between the jaws.
  for (final ant in game.ants) {
    if (!ant.scooping || !mesh.camera.visible(ant.at, 140)) continue;
    final job = ant.job!;
    final scale = modelScale(ant, game.species);
    final body = bodyFrame(ant.at, ant.heading, false);
    final patch = const Scoop(0).grain(
      body,
      scale,
      ant.caste == Caste.army || game.species == Species.bull,
    );
    mesh.disc(patch.above(-4 * scale), 29 * scale, 0x882f170d, sides: 16);
    final seed = Random(game.seed + job.room * 31);
    for (var i = 0; i < 24; i++) {
      final angle = i * 2.4;
      final radius = (8 + seed.nextDouble() * 20) * scale;
      final size = (1.7 + seed.nextDouble() * 3.2) * scale;
      final at =
          patch +
          body.x * (cos(angle) * radius + 6 * scale) +
          body.z * (sin(angle) * radius);
      soilParticle(
        mesh,
        at.above(size - 4 * scale),
        size,
        color: [0xffa96139, 0xffce8247, 0xff84432e, 0xffeca85a][i % 4],
      );
    }
  }
  mesh.flush(canvas);
  // Keep a wall visible even when a short tunnel passes under a chamber rim.
  for (final i in game.walls) {
    final start = game.center(game.sites[i].parent);
    final axis = game.center(i) - start;
    final side = axis.cross(up).unit;
    final mid = start + axis * .5;
    final digger = game.ants
        .where((a) => a.job?.duty == Duty.digWall && a.job?.room == i)
        .firstOrNull;
    final rows = Colony.wallGrains - (digger?.job?.grains ?? 0);
    for (var row = 0; row < rows; row++) {
      for (var col = -1; col <= 1; col++) {
        final brick = mid + side * (col * 26.0) + up * (8 + row * 19.0);
        mesh.oval(
          Frame(brick),
          17,
          14,
          17,
          (row + col).isEven ? 0xff975040 : 0xffc27246,
          sides: 8,
        );
      }
    }
  }
  mesh.flush(canvas);
}

// Keep irregular layers and stones fixed around the opening as it deepens.
void _shaft(Mesh mesh, Spot center, int seed) {
  final rng = Random(seed);
  final floor = mesh.vertex(center, 0xffb56b39);
  const sides = 48;
  final rim = <Vertex>[];
  final lip = <Vertex>[];
  for (var i = 0; i < sides; i++) {
    final a = i * 2 * pi / sides;
    final ray = Spot(cos(a), 0, sin(a));
    final edge = center + ray * (112 + rng.nextDouble() * 14);
    rim.add(mesh.vertex(edge, i.isEven ? 0xff71361f : 0xff66301f));
    final outer = edge + ray * 23 + up * (13 + rng.nextDouble() * 10);
    lip.add(mesh.vertex(outer, i.isEven ? 0xffb46338 : 0xffcd8041));
    soilParticle(
      mesh,
      outer,
      7 + rng.nextDouble() * 6,
      color: i % 3 == 0 ? 0xff81412a : 0xffae5c32,
    );
    for (var j = 0; j < 3; j++) {
      final radius = sqrt(rng.nextDouble()) * 123;
      final size = .7 + rng.nextDouble() * (radius > 90 ? 4 : 1.7);
      final p = center + ray * radius;
      soilParticle(mesh, p, size, color: j.isEven ? 0xff7d4026 : 0xffc78246);
    }
  }
  for (var i = 0; i < sides; i++) {
    final next = (i + 1) % sides;
    mesh.tri(floor, rim[i], rim[next]);
    mesh.tri(rim[i], lip[i], rim[next]);
    mesh.tri(lip[i], lip[next], rim[next]);
  }
}

// Scatter small stones and branching roots in the soil behind the cutaway.
// A fixed seed per patch keeps the details in place as the camera turns.
void _soil(Mesh mesh) {
  final cam = mesh.camera;
  final focus = cam.focus;
  final x = (focus.x / 245).round(), z = (focus.z / 245).round();
  final range = (cam.distance / 245).ceil().clamp(4, 8);
  for (var i = x - range; i <= x + range; i++) {
    for (var j = z - range; j <= z + range; j++) {
      final p = Spot(i * 245.0, focus.y + 170, j * 245.0);
      if (!cam.visible(p, 225)) continue;
      final rng = Random(i * 73856093 ^ j * 19349663);
      double offset() => rng.nextDouble() * 240 - 120;
      for (var k = 0; k < 15; k++) {
        final at = p + Spot(offset(), offset() * .12, offset());
        final r = 1.2 + rng.nextDouble() * 5;
        mesh.oval(
          Frame(at),
          r * 1.4,
          r * .7,
          r,
          k.isEven ? 0xff4b291e : 0xff74412b,
          sides: 4,
          gloss: 0,
        );
      }
      if (rng.nextDouble() > .32) continue;
      var a = p + Spot(offset(), 0, offset());
      var angle = rng.nextDouble() * pi * 2;
      for (var k = 0; k < 7; k++) {
        angle += offset() / 220;
        final b = a + Spot(37 * cos(angle), offset() / 11, 37 * sin(angle));
        mesh.rod(a, b, 7.0 - k, 6.0 - k, 0xff805039, sides: 5);
        if (k.isOdd) {
          final turn = angle + (k == 3 ? .86 : -.9);
          mesh.rod(
            b,
            b + Spot(59 * cos(turn), 7, 59 * sin(turn)),
            3,
            0,
            0xff946047,
          );
        }
        a = b;
      }
    }
  }
}

// Enemy passages are drawn on their own layer, outside the player's paths.
void _enemyTunnels(Mesh mesh, Canvas canvas, Rival rival, int tick) {
  const red = 0xffee593d;
  bool visible(Spot at, double radius) =>
      at.distanceTo(mesh.camera.focus) <
          max(1200, mesh.camera.distance * 1.2) + radius &&
      mesh.camera.visible(at, radius);
  void passage(Spot from, Spot to) {
    final axis = to - from;
    final n = (axis.magnitude / 48).ceil();
    for (var i = 0; i < n; i++) {
      final a = from + axis * (i / n);
      final b = from + axis * ((i + 1) / n);
      mesh.rod(a, b, 27, 27, 0xff9f4327, sides: 8);
      mesh.rod(a.above(21), b.above(21), 15, 15, 0xff512921);
    }
  }

  final nursery = rival.tunnels[1].at;
  final tip = rival.digTip;
  final start = rival.tunnels[rival.nextRoom.parent].at;
  for (final site in rival.tunnels.skip(1)) {
    if (visible(site.at, 370)) passage(rival.tunnels[site.parent].at, site.at);
  }
  if (visible(tip, 310)) passage(start, tip);
  // Draw the floor over the tunnel ends, then the queen and her brood.
  mesh.flush(canvas);
  for (final site in rival.tunnels) {
    final at = site.at;
    if (!visible(at, 135)) continue;
    final radius = at == nursery ? 109.0 : 82.0;
    final rand = Random(at.x.round() ^ at.z.round());
    mesh.disc(at, radius, 0xff95492b);
    mesh.disc(at.above(2), radius, red, inner: radius - 6);
    for (var j = 0; j < 24; j++) {
      final a = j * pi / 12;
      final r = radius - 2 + rand.nextDouble() * 6;
      mesh.oval(
        Frame(at + Spot(r * cos(a), -8, r * sin(a))),
        10 + rand.nextDouble() * 7,
        8 + rand.nextDouble() * 9,
        13,
        j.isEven ? 0xffaf4223 : 0xffcc6033,
        sides: 6,
        gloss: 0,
      );
      final d = rand.nextDouble() * radius;
      mesh.oval(
        Frame(at + Spot(d * cos(a), -2, d * sin(a))),
        3,
        2,
        2,
        0xff73331d,
        sides: 4,
        gloss: 0,
      );
    }
  }
  mesh.flush(canvas);
  if (visible(nursery, 115)) {
    insect(
      mesh,
      bodyFrame(nursery + const Spot(21, 0, 0), pi / 2, false),
      Species.bull,
      .83,
      0,
      caste: Caste.queen,
      walking: false,
      time: tick / 9,
    );
    for (var i = 0; i < rival.eggs; i++) {
      final row = i ~/ 4;
      final column = i % 4;
      final p = nursery + Spot(-29 - row * 19.0, -9, (column - 1.5) * 26.0);
      mesh.oval(Frame(p), 8, 10, 12, 0xffffebc5, sides: 10, gloss: 105);
    }
  }
  for (var i = 0; i < rival.reserve; i++) {
    final room = rival.tunnels[i % rival.tunnels.length].at;
    if (!visible(room, 90)) continue;
    final angle = 2.4 * i + tick / (65 + i);
    final radius = room == nursery ? 82.0 : 54.0;
    final at = room + Spot(cos(angle) * radius, 0, sin(angle) * radius);
    insect(
      mesh,
      bodyFrame(at, angle + pi / 2, false),
      Species.bull,
      .35,
      angle * radius,
      time: tick / 10 + i,
    );
  }
  if (!visible(tip, 310)) return;
  final direction = rival.nextRoom.at - start;
  final heading = atan2(direction.z, direction.x);
  insect(
    mesh,
    bodyFrame(tip.above(19), heading, false),
    Species.bull,
    .58,
    rival.progress * 1.5,
    walking: false,
    scoop: Scoop(rival.progress % Scoop.duration),
    time: tick / 9,
  );
  final age = rival.progress % Scoop.duration;
  if (age >= Scoop.release) {
    final body = bodyFrame(tip.above(19), heading, false);
    final grain = SoilGrain(
      const Scoop(Scoop.release).grain(body, .58, true),
      body.at(-19, -2, 36),
      Scoop.release,
      2.9,
    );
    soilParticle(mesh, grain.at(age), grain.size);
  }
}

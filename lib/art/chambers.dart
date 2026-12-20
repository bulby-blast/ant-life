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
  final viewer = mesh.camera.viewer;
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
  mesh.flush(canvas, sandScale: 3.4);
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
    if (viewer?.room != i &&
        viewer?.room != room.parent &&
        !mesh.camera.visible(start + axis * .5, axis.magnitude * .5 + 50)) {
      continue;
    }
    final vertical = axis.x.abs() + axis.z.abs() < .01;
    if (!vertical) {
      final direction = Spot(axis.x, 0, axis.z).unit;
      (doorways[room.parent] ??= []).add(direction);
      (doorways[i] ??= []).add(direction * -1);
    }
    final side = vertical ? east : axis.cross(up).unit;
    final rim = vertical ? north : up;
    final length = axis.magnitude;
    final arch = viewer != null && !vertical;
    for (var s = 0; s < 12; s++) {
      for (var j = 0; j < (arch ? 12 : 6); j++) {
        final color = j >= 6
            ? 0xff834322
            : [
                0xffe1984b,
                0xffaa572e,
                0xff743628,
                0xff753626,
                0xffa95a2d,
                0xffea9a50,
              ][j];
        // Unroll the floor and sides along the length of the passage.
        Vertex edge(int step, int k) {
          final angle = pi * k / 6;
          final p = start + axis * (step / 12);
          final rise = sin(angle) * (j >= 6 ? 60 : 28);
          return mesh.vertex(
            p + side * (cos(angle) * 38) + rim * (28 - rise),
            color,
            source: start + Spot(angle * 33, 0, length * step / 12),
          );
        }

        final p = edge(s, j);
        final q = edge(s, j + 1);
        final r = edge(s + 1, j);
        final t = edge(s + 1, j + 1);
        mesh.tri(p, q, r);
        mesh.tri(r, q, t);
      }
    }
  }
  mesh.flush(canvas, sandScale: 3.2);
  for (final (i, room) in game.sites.indexed) {
    if (game.capacity[i] == 0 ||
        (viewer?.room != i && !mesh.camera.visible(room.at, 140))) {
      continue;
    }
    final radius = game.capacity[i] == 1 ? 100.0 : 117.0;
    final p = room.at;
    final rand = Random(game.seed + i);
    for (var j = 0; j < 32; j++) {
      final a = j * pi / 16, b = (j + 1) * pi / 16;
      final u = Spot(cos(a), 0, sin(a)), v = Spot(cos(b), 0, sin(b));
      final edge = radius * (.96 + rand.nextDouble() * .08);
      final foot = mesh.vertex(p + u * radius, 0xff753823);
      final next = mesh.vertex(p + v * radius, 0xff753823);
      // Shorter triangles keep the near edge in perspective while zooming.
      final inner = mesh.vertex(p + u * (radius * .57), 0xffce935e);
      final other = mesh.vertex(p + v * (radius * .57), 0xffce935e);
      mesh.tri(mesh.vertex(p, 0xffefc085), inner, other);
      mesh.tri(inner, foot, next);
      mesh.tri(inner, next, other);
      if (doorways[i]?.any((d) => d.dot(u) > .92) ?? false) continue;
      Vertex wall(Spot ray, int color) => mesh.vertex(
        p + ray * radius + up * 30,
        color,
        source: p + ray * (radius + 30),
      );
      final outer = wall(u, 0xffffaf54);
      final last = wall(v, 0xffe78739);
      if (viewer != null) {
        // The cutaway rim becomes a full clay wall when seen from inside.
        final a = mesh.vertex(p + u * radius + up * 88, 0xff653624);
        final b = mesh.vertex(p + v * radius + up * 88, 0xff703c24);
        final roof = mesh.vertex(p.above(120), 0xff311a14);
        mesh.tri(outer, last, a);
        mesh.tri(last, b, a);
        mesh.tri(a, b, roof);
      }
      mesh.tri(foot, next, outer);
      mesh.tri(next, outer, last);
      mesh.oval(
        Frame(p + u * edge + up * 26),
        12,
        10 + rand.nextDouble() * 7,
        12,
        j % 3 == 0 ? 0xffa55736 : 0xffca763c,
        sides: 6,
        stone: true,
        gloss: 0,
      );
      if (j % 8 == 1) {
        final base = p + u * (radius - 12);
        mesh.rod(base, base.above(42), 3, 2, 0xfff5c17a);
        mesh.oval(Frame(base.above(42)), 10, 8, 10, 0xffffbb2f, sides: 8);
      }
    }
  }
  mesh.flush(canvas, sandScale: 3.2);
  // The cutaway reveals the bottom of the shaft as the digger descends.
  for (final ant in game.ants) {
    if (ant.scooping &&
        (ant.room < 0 || ant.job!.room < 0) &&
        (ant == viewer || mesh.camera.visible(ant.at, 170))) {
      _shaft(mesh, ant.at, game.seed);
    }
  }
  mesh.flush(canvas, sandScale: 2.8);
  // A bank of loose, matte grains surrounds the one between the jaws.
  for (final ant in game.ants) {
    if (!ant.scooping || (ant != viewer && !mesh.camera.visible(ant.at, 140))) {
      continue;
    }
    final job = ant.job!;
    final scale = modelScale(ant, game.species);
    final body = bodyFrame(ant.at, ant.heading, false);
    final patch = const Scoop(0).grain(
      body,
      scale,
      ant.caste == Caste.army || game.species == Species.bull,
    );
    mesh.shadow(patch.above(-4 * scale), 35 * scale, 0xea2f170d);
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
  mesh.flush(canvas, sandScale: 3.2);
}

// Keep irregular layers and stones fixed around the opening as it deepens.
void _shaft(Mesh mesh, Spot center, int seed) {
  final rng = Random(seed);
  const sides = 48;
  final rings = List.generate(6, (_) => <Vertex>[]);
  final floor = mesh.vertex(center, 0xffffc980);
  for (var i = 0; i < sides; i++) {
    final a = i * 2 * pi / sides;
    final ray = Spot(cos(a), 0, sin(a));
    final edge = 114 + 5 * sin(a * 5) + rng.nextDouble() * 9;
    final height = 17 + 6 * cos(a * 3) + rng.nextDouble() * 9;
    for (final (j, band) in const [
      (.3, 0.0, 0xffe6a96b),
      (.6, 0.0, 0xffcf925b),
      (.86, .05, 0xffad673d),
      (1.0, .18, 0xff633520),
      (1.09, .85, 0xffb37342),
      (1.23, 1.0, 0xffcd8848),
    ].indexed) {
      final p = center + ray * (edge * band.$1) + up * (height * band.$2);
      rings[j].add(
        mesh.vertex(
          p,
          tint(band.$3, .92 + rng.nextDouble() * .16),
          source: center + ray * (edge * band.$1 + height * band.$2),
        ),
      );
    }
    // Build an uneven bank of broken clods around the exposed sand.
    for (var j = 0; j < 5; j++) {
      final r = j == 0 ? 6 + rng.nextDouble() * 9 : 1.2 + 4 * rng.nextDouble();
      final f = j == 0 ? 1.17 : .92 + rng.nextDouble() * .37;
      final p =
          center +
          ray * (edge * f) +
          up * (height * ((f - .94) * 6).clamp(0.0, 1.0));
      soilParticle(
        mesh,
        p,
        r,
        color: [0xffc38a57, 0xff935332, 0xffe2a568, 0xff9b623e][rng.nextInt(4)],
      );
    }
  }
  for (var i = 0; i < sides; i++) {
    final next = (i + 1) % sides;
    mesh.tri(floor, rings.first[i], rings.first[next]);
    for (var j = 1; j < rings.length; j++) {
      final inner = rings[j - 1], outer = rings[j];
      mesh.tri(inner[i], outer[i], inner[next]);
      mesh.tri(outer[i], outer[next], inner[next]);
    }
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
      // The cutaway has packed earth behind every gap between rooms.
      Vertex corner(double x, double z) {
        final q = p + Spot(x, 0, z);
        final glow = (1 - (q - focus).magnitude / (cam.distance + 600)).clamp(
          .0,
          1.0,
        );
        final fade = (glow * 5).clamp(0.0, 1.0);
        final shade = mix(0xff21141a, 0xff673b26, glow);
        return mesh.vertex(
          q,
          (shade & 0xffffff) | ((fade * 255).round() << 24),
        );
      }

      final a0 = corner(-122.5, -122.5), b0 = corner(122.5, -122.5);
      final c0 = corner(-122.5, 122.5), d0 = corner(122.5, 122.5);
      mesh.tri(a0, b0, c0);
      mesh.tri(b0, d0, c0);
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
        stone: true,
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
  mesh.flush(canvas, sandScale: 3.2);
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

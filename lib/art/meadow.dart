import 'dart:math';
import 'dart:ui';

import '../game/colony.dart';
import '../game/nest.dart';
import 'mesh.dart';

/// Only patches within sight of the camera are generated. Plant placement is
/// tied to world coordinates so a return trip passes the same landmarks.
class Meadow {
  Meadow(this.mesh, this.game);
  final Mesh mesh;
  final Colony game;

  void paint(Canvas canvas) {
    terrain(canvas, game.seed);
    _suppliesAndNest();
  }

  void terrain(Canvas canvas, int seed) {
    final cam = mesh.camera;
    final w = cam.size.width, h = cam.size.height;
    canvas.drawRect(
      Offset.zero & cam.size,
      Paint()
        ..shader = Gradient.linear(
          Offset.zero,
          Offset(0, h * .44),
          const [Color(0xff8ed8e7), Color(0xfffff8c7), Color(0xffdbedac)],
          const [0, .5, 1],
        ),
    );
    final sun = Offset(w * (.5 + .38 * cos(cam.yaw)), h * .14);
    canvas.drawCircle(
      sun,
      h * .42,
      Paint()
        ..shader = Gradient.radial(
          sun,
          h * .42,
          const [Color(0xfffffedd), Color(0x99fff3a2), Color(0x00fff09b)],
          const [0, .45, 1],
        ),
    );
    const step = 76.0;
    final x0 = (cam.focus.x / step).floor(), z0 = (cam.focus.z / step).floor();
    List<Vertex>? prev;
    for (var j = z0 - 27; j <= z0 + 27; j++) {
      final row = <Vertex>[];
      for (var i = x0 - 27; i <= x0 + 27; i++) {
        final p = ground(i * step, j * step);
        final path = (p.x - 600 - 135 * sin(p.z / 260)).abs();
        final trail = min(path, (p.z - 65 * sin((p.x - 600) / 230)).abs());
        final mixLevel = ((trail - 52) / 105).clamp(0.0, 1.0);
        final light =
            1.00 +
            .13 * sin(p.x / 44 + p.z / 39) +
            .12 * sin(p.x / 120 + p.z / 56) +
            .12 * cos(p.z / 115 - p.x / 80);
        row.add(
          mesh.vertex(p, tint(mix(0xffe1ad78, 0xff92c85c, mixLevel), light)),
        );
      }
      if (prev != null) {
        for (var i = 1; i < row.length; i++) {
          mesh.tri(prev[i - 1], row[i - 1], row[i]);
          mesh.tri(row[i], prev[i], prev[i - 1]);
        }
      }
      prev = row;
    }
    mesh.flush(canvas, sandScale: 3.1);

    final shadows = Mesh(cam);
    final cx = (cam.focus.x / 165).round(), cz = (cam.focus.z / 165).round();
    for (var x = cx - 11; x <= cx + 11; x++) {
      for (var z = cz - 11; z <= cz + 11; z++) {
        final rand = Random((x * 91771 ^ z * 131027 ^ seed) & 0x7fffffff);
        final p = ground(
          (x + rand.nextDouble() * .8) * 165,
          (z + rand.nextDouble() * .8) * 165,
        );
        final distance = p.distanceTo(cam.focus);
        if (distance > 1800 || !cam.visible(p, 200)) continue;
        final near = distance < 850;
        final path = min(
          (p.x - 600 - 135 * sin(p.z / 260)).abs(),
          (p.z - 65 * sin((p.x - 600) / 230)).abs(),
        );
        final tall = path > 105 && distance > 110;
        final kind = landmark(seed, x, z);
        final height = 80 + rand.nextDouble() * 160;
        final projection = cam.project(p);
        // Keep the view between the lens and the player clear.
        final blocksView =
            projection.z < cam.distance - 30 &&
            (projection.x - cam.center.dx).abs() < cam.size.width * .27;
        if (near) {
          if (distance < 550) _litter(p, rand);
          for (var i = 0; i < 7; i++) {
            final a = ground(
              p.x + rand.nextDouble() * 120 - 60,
              p.z + rand.nextDouble() * 120 - 60,
            );
            if (path < 64) {
              _pebble(a, rand);
            } else {
              _grass(a, 11 + rand.nextDouble() * 32);
            }
          }
        }
        if (blocksView || !tall) continue;
        // Tree crowns reach 375 units beyond their trunks. A trunk at
        // the edge of the view can still put a branch in front of the lens.
        if (kind == Landmark.tree &&
            cam.distance > 0 &&
            (p - cam.focus).dot(cam.ahead) < 375) {
          continue;
        }
        if (near) {
          final r = kind == Landmark.tree
              ? 90.0
              : kind == Landmark.mushroom
              ? height * .41
              : height * .25;
          shadows.shadow(
            p + Spot(r * .58, 0, r * .45),
            r * 1.75,
            0xa1172207,
            onGrass: true,
            sides: 12,
          );
          shadows.shadow(p, r * .92, 0x95101b06, onGrass: true, sides: 12);
        }
        if (kind == Landmark.tree) {
          _tree(p, height + 420);
        } else if (kind == Landmark.mushroom) {
          _mushroom(p, height * .55);
        } else if (kind == Landmark.flower) {
          _daisy(p, height);
        } else if (kind == Landmark.rock) {
          final r = height * .23;
          mesh.oval(
            Frame(p),
            r,
            r * .84,
            r * 1.2,
            0xff93917b,
            sides: 6,
            gloss: 0,
          );
        } else if (kind == Landmark.clover) {
          final top = p.above(height * .56);
          mesh.rod(p, top, 5, 3, 0xff50892a, sides: 5);
          for (var j = 0; j < 3; j++) {
            final dir = Spot(cos(j * 2 * pi / 3), 0, sin(j * 2 * pi / 3));
            mesh.oval(
              Frame(top + dir * 29, x: dir, z: dir.cross(const Spot(0, 1))),
              33,
              6,
              26,
              0xff69ba32,
              sides: 8,
              gloss: 24,
            );
          }
        } else {
          _grass(p, height * .55);
        }
      }
    }
    shadows.flush(canvas);
  }

  void _suppliesAndNest() {
    final cam = mesh.camera;
    if (game.capacity.first > 0 && cam.visible(surface, 140)) {
      mesh.disc(surface, 76, 0xff98542b, inner: 44, onGrass: true);
      mesh.disc(surface, 44, 0xff391e18, onGrass: true);
      for (var i = 0; i < 18; i++) {
        final a = i * 2 * pi / 18;
        final p = ground(surface.x + cos(a) * 63, sin(a) * 63);
        mesh.oval(
          Frame(p),
          17,
          9 + i % 4 * 1.5,
          17,
          i.isEven ? 0xffbf7535 : 0xffd38d46,
          sides: 6,
        );
      }
    }
    for (final (x, z) in cam.pods) {
      if (!game.openedPods.contains((x, z))) pod(podCenter(x, z));
    }
    if (cam.visible(game.berries, 60)) supplies(mesh, game.berries, false);
    if (cam.visible(game.dew, 60)) supplies(mesh, game.dew, true);
  }

  // Fallen leaves have a raised vein, curled edges and a short stalk.
  void _litter(Spot p, Random rand) {
    for (var j = 0; j < 3; j++) {
      final center = ground(
        p.x + rand.nextDouble() * 154 - 77,
        p.z + rand.nextDouble() * 154 - 77,
      );
      final angle = rand.nextDouble() * 2 * pi;
      final axis = Spot(cos(angle), 0, sin(angle));
      final side = Spot(-axis.z, 0, axis.x);
      final r = rand.nextDouble() * 15 + 9;
      final hue = [
        0xff996433,
        0xffc29542,
        0xff714022,
        0xff73862f,
      ][rand.nextInt(4)];
      final mid = center.above(4);
      final start = center - axis * r;
      final tip = center + axis * r + up * 6;
      final spine = mesh.vertex(mid, tint(hue, 1.27));
      for (final sign in [-1, 1]) {
        final edge = mesh.vertex(
          center + side * (sign * r * .48) + up * 2,
          hue,
        );
        mesh.tri(spine, edge, mesh.vertex(start, tint(hue, .69)));
        mesh.tri(spine, edge, mesh.vertex(tip, tint(hue, 1.1)));
      }
      mesh.rod(start - axis * 6, mid, .85, .5, 0xff806038, sides: 4);
    }
  }

  void _pebble(Spot p, Random rand) {
    final r = rand.nextDouble() * 6 + 2;
    final a = mesh.vertex(p + east * r, 0xffa97843);
    final b = mesh.vertex(p + north * r, 0xffdba463);
    final c = mesh.vertex(p - east * r, 0xffb88749);
    final d = mesh.vertex(p.above(r * .55), 0xfff7d689);
    mesh.tri(a, b, d);
    mesh.tri(b, c, d);
    mesh.tri(c, a, d);
  }

  void _grass(Spot p, double height) {
    for (var i = 0; i < 5; i++) {
      final a = i * 2.4 + sin(p.x * .04 + p.z * .01);
      final d = Spot(cos(a), 0, sin(a));
      final width = Spot(-d.z, 0, d.x) * height * .085;
      final base = p + d * (height * .22);
      final tip = p.above(height * (1 - i * .085)) + d * height * .54;
      final tipColor = i.isEven ? 0xffbbce61 : 0xff99b257;
      final v = mesh.vertex(tip, tipColor);
      final root = mesh.vertex(base.above(-4), 0xff325527);
      final bend = (base + tip) * .5 + up * (height * .15);
      final mid = mesh.vertex(bend + d * (height * .045), 0xffa7bd53);
      final left = mesh.vertex(base - width, 0xff335124);
      final right = mesh.vertex(base + width, 0xff537328);
      final l = mesh.vertex(bend - width * .67, 0xff587932);
      final r = mesh.vertex(bend + width * .67, 0xff7a983e);
      mesh.tri(root, left, mid);
      mesh.tri(root, right, mid);
      mesh.tri(left, l, mid);
      mesh.tri(right, r, mid);
      mesh.tri(l, mid, v);
      mesh.tri(mid, r, v);
      if (i == 0 && height > 30 && mesh.camera.focus.distanceTo(p) < 480) {
        final bead = bend + d * 2 + up * 2;
        mesh.oval(Frame(bead), 3.6, 4.3, 3.6, 0xff90c7af, sides: 8, gloss: 180);
        mesh.oval(
          Frame(bead + const Spot(-1, -2, -2)),
          1,
          1,
          1,
          0xfff5fffd,
          sides: 6,
        );
      }
    }
  }

  void _tree(Spot p, double h) {
    mesh.rod(p.above(-20), p.above(h), 65, 29, 0xff714128, sides: 9);
    if (mesh.camera.focus.distanceTo(p) < 950) {
      for (var i = 0; i < 12; i++) {
        final axis = Spot(cos(i * .524), 0, sin(i * .524));
        mesh.rod(
          p + axis * 60,
          p.above(h * .68) + axis * 36,
          6 + i % 3 * 1.3,
          2,
          i.isEven ? 0xff482a1d : 0xff885036,
          sides: 4,
        );
      }
    }
    for (var i = 0; i < 5; i++) {
      final d = Spot(cos(i * 1.257), 0, sin(i * 1.257));
      mesh.rod(p.above(87) + d * 35, p + d * 125, 23, 6, 0xff77472b);
    }
    for (var j = 0; j < 4; j++) {
      final branch =
          p.above(h - 65 * j) + Spot(cos(j * 2) * 160, 0, sin(j * 2) * 160);
      mesh.rod(p.above(h - 115 - 65 * j), branch, 24, 8, 0xff6c3921);
      mesh.oval(
        Frame(branch),
        197,
        145,
        215,
        j.isEven ? 0xff549536 : 0xff81af2b,
        sides: 8,
        gloss: 0,
      );
    }
  }

  void _daisy(Spot p, double h) {
    final head = p.above(h) + const Spot(20, 0, 0);
    mesh.rod(p, head, 6, 3, 0xff66931b, sides: 5);
    for (var j = 0; j < 8; j++) {
      final a = j * pi / 4;
      final d = Spot(cos(a), 0, sin(a));
      final side = Spot(-d.z, 0, d.x);
      final base = mesh.vertex(head, 0xffffd36a);
      final tip = mesh.vertex(
        head + d * 45 + up * (9 + 3 * sin(a * 4)),
        0xffffffff,
      );
      final left = mesh.vertex(head + d * 27 - side * 10, 0xfffff9db);
      final right = mesh.vertex(head + d * 27 + side * 10, 0xfff4edd9);
      mesh.tri(base, left, tip);
      mesh.tri(base, right, tip);
    }
    mesh.oval(Frame(head), 14, 10, 14, 0xffffb21a, sides: 8);
    _grass(p, 51);
  }

  void _mushroom(Spot p, double h) {
    final cap = p.above(h);
    mesh.rod(p.above(-6), cap, 17, 10, 0xffffe1a3);
    mesh.oval(Frame(cap), h * .65, h * .37, h * .65, 0xffed4e20, sides: 10);
    for (var j = 0; j < 5; j++) {
      final tip =
          cap.above(h * .32) +
          Spot(cos(j * 1.257) * h * .38, 0, sin(j * 1.257) * h * .38);
      mesh.oval(Frame(tip), 9, 6, 9, 0xfffff2d7, sides: 6);
    }
  }

  void pod(Spot p) {
    mesh.oval(Frame(p), 24, 31, 24, 0xffce48ee, sides: 12, gloss: 120);
    for (var j = 0; j < 6; j++) {
      final dir = Spot(cos(j * pi / 3), 0, sin(j * pi / 3));
      mesh.rod(p.above(-26), p.above(-18) + dir * 37, 9, 1, 0xff418a2e);
      mesh.oval(Frame(p + dir * 23), 4, 6, 4, 0xffffdd49, sides: 6);
    }
    mesh.rod(p.above(29), p.above(42), 5, 2, 0xff478b31);
  }
}

void supplies(Mesh mesh, Spot p, bool water, {double size = 1}) {
  if (water) {
    mesh.oval(
      Frame(p.above(21 * size)),
      21 * size,
      24 * size,
      21 * size,
      0xff3ddcfc,
      sides: 12,
      gloss: 170,
    );
    mesh.rod(
      p.above(32 * size),
      p.above(61 * size),
      18 * size,
      0,
      0xff54dfff,
      sides: 10,
    );
  } else {
    for (final offset in [
      const Spot(-13, -13),
      const Spot(13, -13),
      const Spot(0, -33),
    ]) {
      mesh.oval(
        Frame(p + offset * size),
        16 * size,
        16 * size,
        16 * size,
        0xffed2445,
        sides: 10,
        gloss: 130,
      );
    }
    mesh.rod(
      p.above(44 * size),
      p + const Spot(22, -57) * size,
      7 * size,
      .2,
      0xff4b8f18,
    );
  }
}

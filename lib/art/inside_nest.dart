import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../game/colony.dart';
import '../game/nest.dart';
import '../game/pose.dart';
import '../game/visit.dart';
import 'ant_model.dart';
import 'camera.dart';
import 'mesh.dart';

/// The lens sits between the scout's eyes, facing along the nursery passage.
Camera scoutCamera(NestVisit visit, Size size) {
  final a = visit.scout;
  final sway = sin(a.stride / 7);
  final slope =
      (NestVisit.floor(a.at.z + 22) - NestVisit.floor(a.at.z - 22)) / 44;
  final pitch = (-.016 + atan(slope) * cos(visit.yaw) * .78 + visit.tilt).clamp(
    -.88,
    1.05,
  );
  return Camera(
    size,
    a.at.above(24 + .65 * sway),
    visit.yaw,
    pitch,
    0,
    underground: true,
    focalScale: .62 * visit.zoom,
  );
}

Spot? pathAt(Camera camera, Offset touch) {
  final p = (touch - camera.center) / camera.focal;
  final ray = camera.forward + camera.right * p.dx + camera.down * p.dy;
  for (var i = 1; i <= 220; i++) {
    final point = camera.eye + ray * (i * 2.0);
    if (point.x.abs() > NestVisit.width(point.z)) return null;
    final floor = NestVisit.floor(point.z);
    if (point.y >= floor) return Spot(point.x, floor, point.z);
  }
  return null;
}

class InsideNest extends StatelessWidget {
  const InsideNest(this.visit, this.tick, this.camera, {super.key});
  final NestVisit visit;
  final int tick;
  final Camera camera;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      // Keep the clay and roots still while the ants move around the nursery.
      RepaintBoundary(
        child: CustomPaint(painter: _Tunnel(visit.nest.queenId, camera)),
      ),
      CustomPaint(painter: _Nursery(visit, tick, camera)),
    ],
  );
}

class _Tunnel extends CustomPainter {
  _Tunnel(this.seed, this.camera);
  final int seed;
  final Camera camera;

  @override
  bool shouldRepaint(_Tunnel old) =>
      old.seed != seed ||
      old.camera.eye != camera.eye ||
      old.camera.yaw != camera.yaw ||
      old.camera.pitch != camera.pitch ||
      old.camera.focal != camera.focal ||
      old.camera.size != camera.size;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.drawColor(const Color(0xff24130e), BlendMode.src);
    final mesh = Mesh(camera);
    _burrow(mesh);
    mesh.flush(canvas, sandScale: 6);
    _details(mesh);
    mesh.flush(canvas, sandScale: 5);
    canvas.restore();
  }

  // Uneven rings of packed clay form both rooms and the sloping tunnel.
  // Each ring shares its vertices with the next, including the floor.
  void _burrow(Mesh mesh) {
    final rng = Random(seed);
    const sides = 60;
    List<Vertex>? previous;
    for (var j = 0; j <= 66; j++) {
      final z = -106.0 + j * 8;
      final end = min(1.0, min(j, 66 - j) / 6);
      final w = NestVisit.width(z) * sqrt(end);
      final h = 47 * end + w * .56;
      final y = NestVisit.floor(z);
      final row = <Vertex>[];
      final boundary = j == 6 || j == 60 ? <Vertex>[] : null;
      for (var i = 0; i < sides; i++) {
        final angle = i * 2 * pi / sides;
        final rough = rng.nextDouble();
        final ground = i >= 35 && i <= 55;
        final rise = ground ? 0.0 : (sin(angle) + .5) / 1.5;
        final x = cos(angle) * (w + (rough - .5) * 9 * end);
        final height = rise * (h + 10 * rough);
        final p = Spot(x, y - height, z);
        final pool = exp(-pow((z - 249) / 98, 2) - pow((x + 16) / 123, 2));
        final band = sin(height * .24 + z * .063 + sin(x * .11));
        final earth = ground
            ? 0xff945638
            : mix(0xff6c3928, 0xffaa6038, .5 + band * .32);
        final light =
            (.4 + rough * .27 + .9 * pool + .08 * band) *
            (ground ? 1.0 : .58 + rise * .23);
        // Use a flat patch on each end wall so the grains don't pinch
        // together where the passage closes. Wrap the rest in six repeats.
        Spot cap() => Spot(x, 0, height - h * .5);
        final vertex = mesh.vertex(
          p,
          tint(earth, light * 1.42),
          source: end < 1 ? cap() : Spot(i * 768 / sides, 0, -z),
        );
        row.add(vertex);
        // Reuse the boundary ring with separate coordinates on each side.
        boundary?.add(Vertex(vertex.p, vertex.color, cap()));
      }
      // Close the seam with the same geometry but the end of the texture.
      row.add(
        end < 1
            ? row.first
            : Vertex(row.first.p, row.first.color, Spot(768, 0, -z)),
      );
      boundary?.add(boundary.first);
      final current = j == 6 ? boundary! : row;
      if (previous != null) {
        for (var i = 0; i < sides; i++) {
          final k = i + 1;
          mesh.tri(previous[i], previous[k], current[i]);
          mesh.tri(current[i], previous[k], current[k]);
        }
      }
      previous = j == 60 ? boundary! : row;
    }
  }

  void _details(Mesh mesh) {
    final rng = Random(seed * 37);
    const shades = [0xff74452e, 0xff603622, 0xffce8958, 0xff996044, 0xff73402d];
    for (var i = 0; i < 1450; i++) {
      final z = rng.nextDouble() * 445 - 80;
      final w = NestVisit.width(z);
      final x = (rng.nextDouble() * 2 - 1) * w * .92;
      final p = Spot(x, NestVisit.floor(z), z);
      final r =
          .28 + pow(rng.nextDouble(), 4) * (x.abs() > w * .75 ? 6.0 : 1.75);
      final color = shades[rng.nextInt(shades.length)];
      if (!camera.visible(p, r * 2) || camera.project(p).z > 240) continue;
      mesh.oval(
        Frame(p.above(.1)),
        r * 1.45,
        r * .77,
        r,
        color,
        sides: 5,
        gloss: 0,
      );
    }
    for (var j = 0; j < 58; j++) {
      final z = -75.0 + j * 8;
      final w = NestVisit.width(z);
      final h = 47 + w * .56;
      for (final side in [-1.0, 1.0]) {
        for (var i = 0; i < 5; i++) {
          final a = (i + rng.nextDouble()) * .399 - .5;
          final p = Spot(
            side * (w + 2) * cos(a),
            NestVisit.floor(z) - (sin(a) + .5) * h / 1.5,
            z,
          );
          final r = 2 + rng.nextDouble() * 6;
          final color = shades[rng.nextInt(shades.length)];
          if (!camera.visible(p, r * 2)) continue;
          mesh.oval(
            Frame(p),
            r * 1.2,
            r * .69,
            r * 1.25,
            tint(color, .92),
            stone: true,
            sides: 8,
            gloss: 0,
          );
        }
        if (j % 4 != 0) continue;
        var p = Spot(
          side * w * (.3 + rng.nextDouble() * .58),
          NestVisit.floor(z) - h,
          z,
        );
        final length = 4 + rng.nextDouble() * 5;
        for (var k = 0; k < 7; k++) {
          final q = p + Spot(sin(k * 1.5 + j) * 4, length, cos(j + k) * 6);
          mesh.rod(p, q, 2.5 - .33 * k, 2.17 - .33 * k, 0xff96613b);
          if (k == 3 || k == 5) {
            mesh.rod(p, p + Spot(side * 8, 12, 6), 1, .08, 0xffc79869);
          }
          p = q;
        }
      }
    }
  }
}

class _Nursery extends CustomPainter {
  _Nursery(this.visit, this.tick, this.camera);
  final NestVisit visit;
  final int tick;
  final Camera camera;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    final mesh = Mesh(camera);
    _brood(mesh, canvas);
    mesh.flush(canvas);
    _sunlight(canvas);
    _dust(canvas);
    _feelers(mesh);
    mesh.flush(canvas);
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = RadialGradient(
          radius: .76 * size.longestSide / size.shortestSide,
          colors: const [
            Color(0x00000000),
            Color(0x090f0401),
            Color(0xad160905),
          ],
          stops: const [0, .45, 1],
        ).createShader(Offset.zero & size),
    );
    canvas.restore();
  }

  void _brood(Mesh mesh, Canvas canvas) {
    final nest = visit.nest;
    final time = tick / Colony.hz;
    const queen = NestVisit.queen;
    void shadow(Spot base, double radius) {
      for (final k in [1.3, 1.1, .9, .7]) {
        mesh.disc(base, radius * k, 0x321b0c05, sides: 18);
      }
    }

    final eggs = <Spot>[];
    for (var i = 0; i < nest.eggs; i++) {
      final p = Spot(
        -49 + (i % 4) * 13 + 2 * sin(i),
        63,
        222 + (i ~/ 4) * 16 + 2 * cos(i),
      );
      eggs.add(p);
      shadow(p.above(-6.8), 8);
    }
    final workers = <(Spot, double)>[];
    // Two attendants keep moving among the eggs before the first brood hatches.
    for (var i = 0; i < 2 + min(6, nest.reserve); i++) {
      final a = i * 2.4 + time * (.29 + .02 * i);
      final p = queen + Spot(105 * cos(a), 0, 84 * sin(a));
      if (camera.eye.distanceTo(p) < 44) continue;
      workers.add((p, atan2(84 * cos(a), -105 * sin(a))));
      shadow(p, 14);
    }
    final heading = -.32 + sin(time * .54) * .12;
    final body = bodyFrame(queen, heading, false);
    for (final x in [-41.0, -19.0, 1.0, 22.0]) {
      shadow(body.at(x, 0, 0), 21);
    }
    for (final side in [-1.0, 1.0]) {
      for (var i = -1; i <= 1; i++) {
        shadow(
          body.at(
            (37 * i + 9 * (i.isEven ? side : -side)) * .82,
            0,
            side * (i == 0 ? 47 : 41) * .82,
          ),
          2.5,
        );
      }
    }
    mesh.flush(canvas);
    for (final egg in eggs) {
      mesh.oval(Frame(egg), 5.5, 7, 8.5, 0xffffebc6, sides: 12, gloss: 130);
    }
    for (final (p, heading) in workers) {
      insect(
        mesh,
        bodyFrame(p, heading, false),
        Species.bull,
        .33,
        time * 30,
        time: time * 3 + heading,
      );
    }
    // The queen turns slowly towards the eggs and tests them with her feelers.
    insect(
      mesh,
      body,
      Species.bull,
      .82,
      0,
      caste: Caste.queen,
      walking: false,
      time: time * 2.7,
      biteAge: (tick + 47) % 135,
    );
  }

  void _sunlight(Canvas canvas) {
    // A narrow shaft lights the brood. Project its ends so the light
    // stays in the room when the scout turns to look behind it.
    final high = camera.project(const Spot(-69, -85, 237));
    final low = camera.project(const Spot(-19, 70, 239));
    if (high.z < 12 || low.z < 12) return;
    final a = Offset(high.x, high.y), b = Offset(low.x, low.y);
    final width = camera.focal * 31 / low.z;
    final axis = b - a;
    if (axis.distance < 1) return;
    final side = Offset(-axis.dy, axis.dx) / axis.distance;
    final beam = Paint()..blendMode = BlendMode.screen;
    for (var i = 1; i <= 9; i++) {
      final offset = side * (width * i / 9);
      final path = Path()
        ..addPolygon([
          a - offset * .4,
          b - offset,
          b + offset,
          a + offset * .4,
        ], true);
      beam.shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: const [Color(0x0bffdb82), Color(0x05ffd379), Color(0x00ffdb76)],
      ).createShader(path.getBounds());
      canvas.drawPath(path, beam);
    }
  }

  void _dust(Canvas canvas) {
    final rng = Random(59);
    for (var i = 0; i < 72; i++) {
      final point = Spot(
        rng.nextDouble() * 196 - 98 + sin(tick / 43 + i) * 5,
        60 - (rng.nextDouble() * 110 + tick * .1) % 110,
        rng.nextDouble() * 170 + 155,
      );
      if (!camera.visible(point, 2)) continue;
      final p = camera.project(point);
      canvas.drawCircle(
        Offset(p.x, p.y),
        (camera.focal * .18 / p.z).clamp(.5, 2.4),
        Paint()..color = const Color(0x82ffe7a5),
      );
    }
  }

  void _feelers(Mesh mesh) {
    // The tips sweep independently across the lower corners of the view.
    final cam = mesh.camera;
    final w = cam.size.width;
    final h = cam.size.height;
    Spot p(double x, double y) =>
        cam.eye +
        cam.forward * 26 +
        cam.right * ((x * w - cam.center.dx) * 26 / cam.focal) +
        cam.down * ((y * h - cam.center.dy) * 26 / cam.focal);
    final scale = h / cam.focal;
    for (final s in [-1.0, 1.0]) {
      final sweep = sin(tick / 15 + s * 2);
      final a = p(.5 + s * .18, 1.04);
      final b = p(.5 + s * (.36 + .04 * sweep), .79);
      final c = p(.5 + s * (.27 + .055 * sweep), .64 + .06 * sweep);
      mesh.rod(a, b, .42 * scale, .24 * scale, 0xff562614);
      mesh.rod(b, c, .24 * scale, .12 * scale, 0xff391710);
      mesh.oval(
        Frame(c),
        .22 * scale,
        .27 * scale,
        .22 * scale,
        0xff421b10,
        sides: 8,
      );
    }
  }

  @override
  bool shouldRepaint(_Nursery oldDelegate) => true;
}

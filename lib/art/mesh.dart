import 'dart:math';
import 'dart:typed_data';
import 'dart:ui';

import '../game/nest.dart';
import '../game/pose.dart';
import 'camera.dart';
import 'earth.dart';

export '../game/pose.dart' show Frame, east, north, up;

class Vertex {
  const Vertex(this.p, this.color, this.source);
  final Spot source;
  final Spot p;
  final int color;
}

int tint(int color, double light, [double shine = 0]) {
  int channel(int c) => min(255, ((c & 255) * light + shine).toInt());
  return 0xff000000 |
      (channel(color >> 16) << 16) |
      (channel(color >> 8) << 8) |
      channel(color);
}

int mix(int a, int b, double t) {
  int channel(int shift) {
    final v = (a >> shift) & 255;
    return (v + (((b >> shift) & 255) - v) * t).round();
  }

  return 0xff000000 | channel(16) << 16 | channel(8) << 8 | channel(0);
}

/// Project triangles, batch them from far to near and submit one vertex buffer
/// per layer. No platform-specific GL context is needed.
class Mesh {
  Mesh(this.camera);
  final Camera camera;
  final _buckets = <int, List<Vertex>>{};
  int _count = 0;
  static final _sun = const Spot(-.55, -.85, -.38).unit;

  Vertex vertex(Spot point, int color, {Spot? source}) {
    final p = camera.project(point);
    if (!camera.underground && p.z > 650 && (color >> 24) == 255) {
      color = mix(color, 0xffdbedac, ((p.z - 650) / 1280).clamp(0.0, 1.0));
    }
    return Vertex(p, color, source ?? point);
  }

  Vertex lit(Spot p, Spot normal, int color, [double gloss = 0]) {
    final light = .68 + .37 * normal.dot(_sun) - .10 * normal.y;
    var specular = 0.0;
    if (gloss > 0) {
      final h = ((camera.eye - p).unit + _sun).unit;
      final s = max(0.0, normal.dot(h));
      final s4 = s * s * s * s;
      specular = s4 * s4 * s4 * s4 * gloss;
    }
    return vertex(p, tint(color, light, specular));
  }

  void tri(Vertex a, Vertex b, Vertex c, {double bias = 0}) {
    if (a.p.z < 5 || b.p.z < 5 || c.p.z < 5) {
      // At eye height the ground often straddles the lens. Keep the part
      // in front of the near plane instead of leaving a hole underfoot.
      if (camera.viewer == null || (a.p.z < 5 && b.p.z < 5 && c.p.z < 5)) {
        return;
      }
      final clipped = <Vertex>[];
      var previous = c;
      for (final next in [a, b, c]) {
        if ((previous.p.z < 5) != (next.p.z < 5)) {
          clipped.add(_nearEdge(previous, next));
        }
        if (next.p.z >= 5) clipped.add(next);
        previous = next;
      }
      for (var i = 2; i < clipped.length; i++) {
        tri(clipped.first, clipped[i - 1], clipped[i], bias: bias);
      }
      return;
    }
    final w = camera.size.width, h = camera.size.height;
    if ((a.p.x < 0 && b.p.x < 0 && c.p.x < 0) ||
        (a.p.x > w && b.p.x > w && c.p.x > w) ||
        (a.p.y < 0 && b.p.y < 0 && c.p.y < 0) ||
        (a.p.y > h && b.p.y > h && c.p.y > h)) {
      return;
    }
    final key = ((a.p.z + b.p.z + c.p.z) / 3 + bias).floor();
    (_buckets[key] ??= [])
      ..add(a)
      ..add(b)
      ..add(c);
    _count += 3;
  }

  Vertex _nearEdge(Vertex a, Vertex b) {
    final t = (5 - a.p.z) / (b.p.z - a.p.z);
    // Undo perspective before interpolating at depth 5.
    double axis(double x, double y, double center) =>
        center +
        ((x - center) * max(1.0, a.p.z) * (1 - t) +
                (y - center) * max(1.0, b.p.z) * t) /
            5;
    return Vertex(
      Spot(
        axis(a.p.x, b.p.x, camera.center.dx),
        axis(a.p.y, b.p.y, camera.center.dy),
        5,
      ),
      mix(a.color, b.color, t),
      a.source * (1 - t) + b.source * t,
    );
  }

  void flush(Canvas canvas, {double sandScale = 0}) {
    if (_count == 0) return;
    final xy = Float32List(_count * 2);
    final colors = Int32List(_count);
    final shader = sandScale == 0 ? null : Earth.sand;
    final uv = shader == null ? null : Float32List(_count * 2);
    var i = 0;
    final keys = _buckets.keys.toList()..sort();
    for (final key in keys.reversed) {
      for (final v in _buckets[key]!) {
        xy[i * 2] = v.p.x;
        xy[i * 2 + 1] = v.p.y;
        if (uv != null) {
          // Start in world coordinates so the grains stay fixed while the
          // camera moves. Include height to wrap the texture over the rim.
          final p = v.source;
          uv[i * 2] = (p.x + p.y * .45) * sandScale;
          uv[i * 2 + 1] = (p.y * .37 - p.z) * sandScale;
        }
        colors[i++] = v.color;
      }
    }
    final data = Vertices.raw(
      VertexMode.triangles,
      xy,
      colors: colors,
      textureCoordinates: uv,
    );
    canvas.drawVertices(
      data,
      shader == null ? BlendMode.src : BlendMode.modulate,
      Paint()..shader = shader,
    );
    data.dispose();
    _buckets.clear();
    _count = 0;
  }

  /// Smooth-shaded ellipsoid with a separate normal at each vertex.
  void oval(
    Frame f,
    double rx,
    double ry,
    double rz,
    int color, {
    int sides = 10,
    double gloss = 40,
    bool segmented = false,
    bool stone = false,
    int? frontColor,
  }) {
    // The two halves of a stone meet at the equator. Give it its own
    // vertex ring so the texture never collapses across a vertical face.
    final bands = segmented
        ? 20
        : stone
        ? 2 * ((sides + 2) ~/ 4)
        : sides ~/ 2;
    List<Vertex>? prev;
    for (var j = 0; j <= bands; j++) {
      final lat = pi * j / bands - pi / 2;
      // Shallow grooves and dark seams between the plates of an abdomen.
      final seam = segmented && j >= 5 && j <= 15 && (j - 5) % 3 == 0;
      final radius = cos(lat) * (seam ? .943 : 1.0);
      final plate = frontColor != null && j > bands ~/ 2 ? frontColor : color;
      final shade = seam ? tint(plate, .67) : plate;
      final ring = <Vertex>[];
      for (var i = 0; i < sides; i++) {
        final angle = i * 2 * pi / sides;
        final a = radius * cos(angle), b = sin(lat), c = radius * sin(angle);
        final p = f.at(rx * a, ry * b, rz * c);
        final n = (f.x * (a / rx) + f.y * (b / ry) + f.z * (c / rz)).unit;
        final vertex = lit(p, n, shade, gloss);
        if (stone) {
          // Measure distance along the curved face, not its flat footprint.
          final arc = pi / 2 - lat.abs();
          final uv =
              f.origin + Spot(rx * arc * cos(angle), 0, rz * arc * sin(angle));
          ring.add(Vertex(vertex.p, vertex.color, uv));
        } else {
          ring.add(vertex);
        }
      }
      if (prev != null) {
        for (var i = 0; i < sides; i++) {
          final k = (i + 1) % sides;
          if (j > 1) _front(prev[i], prev[k], ring[i]);
          if (j < bands) _front(ring[i], prev[k], ring[k]);
        }
      }
      prev = ring;
    }
  }

  void _front(Vertex a, Vertex b, Vertex c) {
    final u = b.p - a.p, v = c.p - a.p;
    if (u.x * v.y - u.y * v.x > 0) tri(a, b, c);
  }

  /// Tapered cylinders for limbs, antennae and stems.
  void rod(
    Spot a,
    Spot b,
    double start,
    double end,
    int color, {
    int sides = 6,
    bool cullBack = false,
  }) {
    final axis = (b - a).unit;
    final u = axis.cross(axis.y.abs() > .9 ? east : up).unit;
    final v = axis.cross(u);
    Vertex? lastA, lastB;
    for (var i = 0; i <= sides; i++) {
      final angle = i * 2 * pi / sides;
      final normal = u * cos(angle) + v * sin(angle);
      final top = lit(a + normal * start, normal, color);
      final base = lit(b + normal * end, normal, color);
      if (lastA != null && lastB != null) {
        if (cullBack) {
          // Keep the underside of long thin limbs from showing through.
          _front(lastA, base, top);
          _front(lastA, lastB, base);
        } else {
          tri(lastA, top, base);
          tri(lastA, base, lastB);
        }
      }
      lastA = top;
      lastB = base;
    }
  }

  /// A soft shadow fades from the contact patch out to the penumbra.
  void shadow(
    Spot center,
    double radius,
    int color, {
    bool onGrass = false,
    int sides = 16,
  }) {
    final core = vertex(center, color);
    Vertex rim(int i) {
      final angle = i * 2 * pi / sides;
      final x = center.x + radius * cos(angle),
          z = center.z + radius * sin(angle);
      return vertex(
        onGrass ? ground(x, z) : Spot(x, center.y, z),
        color & 0xffffff,
      );
    }

    var last = rim(0);
    for (var i = 1; i <= sides; i++) {
      final next = rim(i);
      tri(core, last, next);
      last = next;
    }
  }

  void disc(
    Spot center,
    double radius,
    int color, {
    bool onGrass = false,
    double inner = 0,
    int sides = 28,
  }) {
    Vertex rim(double angle, double r) {
      final x = center.x + r * cos(angle), z = center.z + r * sin(angle);
      final p = onGrass ? ground(x, z).above(1) : Spot(x, center.y, z);
      return vertex(p, color);
    }

    var a = rim(0, radius), b = rim(0, inner);
    for (var i = 1; i <= sides; i++) {
      final angle = 2 * pi * i / sides;
      final c = rim(angle, radius), d = rim(angle, inner);
      tri(a, b, c);
      if (inner > 0) tri(b, c, d);
      a = c;
      b = d;
    }
  }
}

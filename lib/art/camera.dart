import 'dart:math';
import 'dart:ui';

import '../game/nest.dart';
import '../game/pose.dart';

/// A perspective camera shared by the renderer, selection and aiming.
class Camera {
  Camera(
    this.size,
    this.focus,
    this.yaw,
    this.pitch,
    this.distance, {
    this.underground = false,
    this.focalScale = 1,
    this.viewer,
    this.head,
  });

  /// The midpoint between the eyes, scaled to the ant and the hillside.
  factory Camera.antEyes(
    Size size,
    Ant ant,
    Species species, {
    int tick = 0,
    double turn = 0,
    double tilt = 0,
    double zoom = 1,
  }) {
    final scale = modelScale(ant, species);
    final body = bodyFrame(ant.at, ant.heading, !ant.underground);
    final scoop = ant.scooping && ant.job!.scoopTick > 0
        ? Scoop(ant.job!.scoopTick)
        : null;
    final head = HeadPose(
      species: species,
      caste: ant.caste,
      biteAge: tick - ant.biteTick,
      spray: Spray(tick - ant.sprayTick),
      scoop: scoop,
    );
    // A stride moves the eyes, but breathing at rest leaves the view still.
    final bob = scoop == null ? sin(ant.stride * pi / (14 * scale)) * 1.1 : 0.0;
    final eye = body.at(head.eyeX * scale, (head.eyeY + bob) * scale, 0);
    final yaw = pi / 2 - ant.heading + turn;
    final slope = atan2(body.y.x * sin(yaw) + body.y.z * cos(yaw), body.y.y);
    return Camera(
      size,
      eye,
      yaw,
      (.13 - slope + tilt).clamp(-1.1, 1.32),
      0,
      viewer: ant,
      head: head,
      underground: ant.underground,
      focalScale: .64 / zoom,
    );
  }

  final Ant? viewer;
  final HeadPose? head;
  final Size size;
  final Spot focus;
  final double yaw, pitch, distance, focalScale;
  final bool underground;
  late final right = Spot(cos(yaw), 0, -sin(yaw));
  late final ahead = Spot(sin(yaw), 0, cos(yaw));
  late final forward = ahead * cos(pitch) + const Spot(0, 1) * sin(pitch);
  late final down = const Spot(0, 1) * cos(pitch) - ahead * sin(pitch);
  late final eye = focus - forward * distance;
  late final focal = min(size.height * 1.13, size.width * .89) * focalScale;
  late final center = Offset(
    size.width * .5,
    size.height *
        (viewer != null
            ? .45
            : underground
            ? .47
            : .51),
  );

  Spot project(Spot p) {
    final d = p - eye;
    final depth = d.dot(forward);
    final k = focal / max(1.0, depth);
    return Spot(
      center.dx + d.dot(right) * k,
      center.dy + d.dot(down) * k,
      depth,
    );
  }

  Offset screen(Spot p) {
    final q = project(p);
    return q.z < 8 ? const Offset(-10000, -10000) : Offset(q.x, q.y);
  }

  bool fitsHillLabel(Offset label) =>
      label.dy >= 82 && label.dx >= 110 && label.dx <= size.width - 110;

  bool visible(Spot p, double radius) {
    final q = project(p);
    final pad = focal * radius / max(1.0, q.z);
    return q.z > 12 &&
        q.x > -pad &&
        q.x < size.width + pad &&
        q.y > -pad &&
        q.y < size.height + pad;
  }

  Spot? atDepth(Offset pixel, double y) {
    final offset = (pixel - center) / focal;
    final ray = forward + right * offset.dx + down * offset.dy;
    if (ray.y.abs() < .0001) return null;
    final t = (y - eye.y) / ray.y;
    return t > 0 ? eye + ray * t : null;
  }

  /// Trace the tapped ray to the first hill it touches, then refine the hit.
  Spot? groundAt(Offset pixel) {
    final offset = (pixel - center) / focal;
    final ray = forward + right * offset.dx + down * offset.dy;
    double near = 0;
    for (double far = 16; far <= 2200; far += 16) {
      final p = eye + ray * far;
      if (p.y < ground(p.x, p.z).y) {
        near = far;
        continue;
      }
      var high = far;
      for (var i = 0; i < 12; i++) {
        final mid = (near + high) / 2;
        final test = eye + ray * mid;
        if (test.y >= ground(test.x, test.z).y) {
          high = mid;
        } else {
          near = mid;
        }
      }
      final hit = eye + ray * high;
      return ground(hit.x, hit.z);
    }
    return null;
  }

  Iterable<(int, int)> get pods sync* {
    final col = ((focus.x - firstPodX) / podSpacing).round();
    final row = (focus.z / podSpacing).round();
    for (var x = col - 2; x <= col + 2; x++) {
      for (var z = row - 2; z <= row + 2; z++) {
        final p = podCenter(x, z);
        if (p.distanceTo(focus) < 1600 && visible(p, 60)) yield (x, z);
      }
    }
  }
}

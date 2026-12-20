import 'dart:math';

import 'nest.dart';

const up = Spot(0, -1);
const east = Spot(1, 0);
const north = Spot(0, 0, 1);

// Feet stay planted through the first half of a bite.
const biteContact = 6;
const biteDuration = 2 * biteContact;

/// A local coordinate system for a model. Y increases downwards.
class Frame {
  const Frame(
    this.origin, {
    this.x = east,
    this.y = const Spot(0, 1),
    this.z = north,
  });
  final Spot origin, x, y, z;
  Spot at(double a, double b, double c) => origin + x * a + y * b + z * c;
  Frame shift(double a, double b, double c) =>
      Frame(at(a, b, c), x: x, y: y, z: z);
}

double modelScale(Ant ant, Species species) =>
    species.scale *
    switch (ant.caste) {
      Caste.queen => 1.0,
      Caste.worker => .61,
      Caste.army => .8,
    };

/// Orient a model along its heading and the local slope under its feet.
Frame bodyFrame(Spot feet, double heading, bool outside) {
  final dx = cos(heading), dz = sin(heading);
  if (!outside) return Frame(feet, x: Spot(dx, 0, dz), z: Spot(-dz, 0, dx));
  final slopeX = ground(feet.x + 10, feet.z) - ground(feet.x - 10, feet.z);
  final slopeZ = ground(feet.x, feet.z + 10) - ground(feet.x, feet.z - 10);
  final along = (slopeX * dx + slopeZ * dz).unit;
  final down = slopeZ.cross(slopeX).unit;
  return Frame(feet, x: along, y: down, z: along.cross(down));
}

double _ease(int tick, int from, int to) {
  final t = ((tick - from) / (to - from)).clamp(0.0, 1.0);
  return t * t * (3 - 2 * t);
}

/// Shared by the ant model and the camera between its eyes.
/// All offsets are in model units, before scaling for the species and caste.
class HeadPose {
  HeadPose({
    required Species species,
    required Caste? caste,
    required int biteAge,
    required Spray spray,
    required Scoop? scoop,
  }) {
    radius = caste == Caste.army
        ? 21
        : switch (species) {
            Species.bull => 17.5,
            Species.house => 14.5,
            Species.weaver => 16,
          };
    final bite = (biteAge / biteDuration).clamp(0.0, 1.0);
    lunge = bite < 1 ? sin(pi * bite) : 0;
    crouch = spray.lift * 3 + (scoop?.dip ?? 0) * 4 + 3 * lunge;
    forward = scoop?.forward ?? 8 * lunge;
    dip = scoop?.drop ?? 4 * lunge + crouch;
    gape = scoop?.gape ?? sin(pi * min(1, bite * 2));
  }

  late final double radius, lunge, crouch, forward, dip, gape;
  double get eyeX => 30 + radius * .38 + forward;
  double get eyeY => -34 + dip;
}

/// Pivot about the waist. The last quick flick sends the drop over the head.
class Spray {
  const Spray(this.age);
  final int age;
  static const release = 7;
  static const duration = 24;
  double get lift => _ease(age, 0, 6) - _ease(age, 12, duration);
  double get flick => _ease(age, 5, release) - _ease(age, 8, 13);
  double get angle => 1.13 * lift + .52 * flick;

  Frame abdomen(Frame body, double scale, bool queen, double bob) {
    final along = body.x * cos(angle) + body.y * sin(angle);
    final down = body.y * cos(angle) - body.x * sin(angle);
    final pivot = body.at(-24 * scale, (-26 + bob) * scale, 0);
    return Frame(
      pivot - along * ((queen ? 32 : 24) * scale),
      x: down,
      y: along,
      z: body.z * -1,
    );
  }

  Spot nozzle(Frame abdomen, double scale, bool queen) =>
      abdomen.at(0, -(queen ? 32 : 24) * scale, 0);
}

/// A scoop begins with open jaws and ends with a short backwards toss.
class Scoop {
  const Scoop(this.age);
  final int age;
  static const grains = 10;
  static double grainSize(int i, double scale) => (4.2 + (i % 3) * .7) * scale;
  static const grab = 6;
  static const release = 12;
  static const duration = 21;
  double get dip => _ease(age, 0, grab) - _ease(age, grab, release);
  double get lift => _ease(age, grab, release) - _ease(age, release, 18);
  double get gape =>
      _ease(age, 0, 3) -
      _ease(age, 3, grab) +
      _ease(age, release - 1, release + 1) -
      _ease(age, release + 1, 17);
  double get forward => 6 * dip - 4 * lift;
  double get drop => 16 * dip - 13 * lift;
  Spot grain(Frame body, double scale, bool longJaws) {
    final held = Scoop(age.clamp(grab, release));
    return body.at(
      ((longJaws ? 64 : 55) + held.forward) * scale,
      (-21 + held.drop - 2 * held.lift) * scale,
      0,
    );
  }

  // Use the same positions in the jaws and at the start of the throw.
  Spot looseGrain(Frame body, double scale, bool longJaws, int i) {
    final radius = 3 * sqrt(i) * scale;
    return grain(body, scale, longJaws) +
        body.x * (cos(i * 2.4) * radius) +
        body.z * (sin(i * 2.4) * radius) +
        up * ((i % 3) * 2 * scale);
  }
}

class SoilGrain {
  const SoilGrain(this.start, this.end, this.thrown, this.size);
  final Spot start, end;
  final int thrown;
  final double size;

  Spot at(int tick, {double? floor}) {
    final t = ((tick - thrown) / 11).clamp(0.0, 1.0);
    final bounce = ((tick - thrown - 11) / 4).clamp(0.0, 1.0);
    final landing = Spot(end.x, floor ?? end.y, end.z);
    if (bounce == 1) return landing;
    return (start + (landing - start) * t).above(
      size * (51 * t * (1 - t) + 4 * bounce * (1 - bounce)),
    );
  }
}

import 'dart:math';

import '../game/encounter.dart';
import '../game/nest.dart';
import 'mesh.dart';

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

void insect(
  Mesh mesh,
  Frame body,
  Species species,
  double scale,
  double stride, {
  Caste? caste,
  Insect? visitor,
  bool flash = false,
  bool walking = true,
  int biteAge = 100,
  double time = 0,
}) {
  final queen = caste == Caste.queen;
  final soldier = caste == Caste.army;
  final spider = visitor == Insect.spider;
  final beetle = visitor == Insect.beetle || visitor == Insect.roach;
  final detail = mesh.camera.project(body.origin).z < mesh.camera.focal * 1.05;
  final sides = detail ? 14 : 8;
  final color = flash
      ? 0xfffff2be
      : switch (visitor) {
          Insect.spider => 0xff584278,
          Insect.caterpillar => 0xff85d533,
          Insect.ladybird => 0xffed3729,
          Insect.beetle => 0xff447d98,
          Insect.roach => 0xffac4924,
          Insect.raider => 0xffe33f1c,
          Insect.scout => 0xff704133,
          null => switch (species) {
            Species.weaver => 0xffbd591a,
            Species.bull => 0xffaa321a,
            Species.house => 0xff462b22,
          },
        };
  final abdomen = flash
      ? color
      : visitor == null && species == Species.weaver
      ? 0xff738330
      : beetle
      ? color
      : 0xff412124;
  const dark = 0xff361713;
  final phase = stride * pi / (28 * scale);
  final bob = sin(phase * 2) * 1.1 + sin(time) * .45;
  Spot p(double x, double y, double z) =>
      body.at(x * scale, y * scale, z * scale);
  void shell(
    double x,
    double y,
    double z,
    double a,
    double b,
    double c,
    int col, {
    int? n,
    double gloss = 90,
  }) {
    mesh.oval(
      body.shift(x * scale, y * scale, z * scale),
      a * scale,
      b * scale,
      c * scale,
      col,
      sides: n ?? sides,
      gloss: gloss,
    );
  }

  void leg(Spot a, Spot b, double r, double s, int col) =>
      mesh.rod(a, b, r * scale, s * scale, col, sides: detail ? 6 : 4);

  if (visitor == Insect.caterpillar) {
    for (var i = 0; i < 7; i++) {
      final x = 45.0 - i * 16;
      final lift = max(0.0, sin(time * 2 - i)) * 6;
      shell(x, -16 - lift, 0, 15, 16, 16, i.isEven ? color : 0xffbde346);
      for (final side in [-1.0, 1.0]) {
        shell(x, -5, side * 12, 5, 5, 4, 0xff537413, n: 6);
        if (i == 0) shell(x + 10, -20 - lift, side * 10, 4, 5, 4, dark);
      }
    }
    return;
  }
  // The front and rear legs on one side move with the opposite middle leg.
  for (final side in [-1.0, 1.0]) {
    for (var i = 0; i < (spider ? 4 : 3); i++) {
      final row = i - (spider ? 1.5 : 1.0);
      final swing = phase + pi * (i + (side > 0 ? 1 : 0));
      final lift = walking ? max(0.0, sin(swing)) : 0.0;
      final hip = p(row * 7, -21 + bob, side * 6);
      final knee = p(
        row * 21 + cos(swing) * 4,
        -32 + bob - lift * 4,
        side * 23,
      );
      final ankle = p(
        row * 32 + cos(swing) * 9,
        -5 - lift * 9,
        side * (40 - row.abs() * 5),
      );
      final foot = p(
        row * 37 + cos(swing) * 9,
        -lift * 9,
        side * (47 - row.abs() * 6),
      );
      leg(hip, knee, 2.6, 2.1, color);
      leg(knee, ankle, 2.0, 1.2, dark);
      leg(ankle, foot, 1.3, .7, dark);
      if (detail) leg(foot, foot + body.z * (side * 4 * scale), .8, .25, dark);
      if (detail) {
        mesh.oval(
          Frame(knee),
          2.7 * scale,
          2.7 * scale,
          2.7 * scale,
          dark,
          sides: 6,
        );
      }
    }
  }
  if (visitor == Insect.ladybird) {
    shell(-9, -24 + bob, 0, 43, 31, 33, color);
    shell(27, -22 + bob, 0, 21, 19, 21, dark);
    for (final side in [-1.0, 1.0]) {
      shell(41, -30 + bob, side * 11, 5, 5, 5, 0xffffecc9);
      for (final x in [-30.0, -8.0, 12.0]) {
        shell(x, (x == -8 ? -49 : -45) + bob, side * 16, 7, 5, 6, dark);
      }
    }
    return;
  }
  if (spider) {
    shell(-24, -28 + bob, 0, 31, 25, 24, color);
    shell(18, -27 + bob, 0, 25, 22, 24, color);
    for (final side in [-1.0, 1.0]) {
      shell(38, -33 + bob, side * 9, 9, 10, 9, 0xff191328);
      shell(45, -37 + bob, side * 9, 3, 3, 3, 0xfffffafa);
      shell(32, -33 + bob, side * 19, 5, 5, 5, 0xff191328);
      leg(p(35, -20, side * 9), p(44, -9, side * 8), 4, 1, dark);
    }
    return;
  }
  if (beetle) {
    shell(-42, -27 + bob, 0, 37, 21, 24, abdomen);
  } else {
    // The narrow waist joins the thorax to the larger, armoured abdomen.
    shell(-21, -24 + bob, 0, 11, 5, 5, dark, n: 8);
    shell(-23, -27 + bob, 0, 5, 7, 6, color, n: 8);
    final width = (queen ? 21.0 : 15.0) * scale;
    mesh.oval(
      Frame(
        p(queen ? -56 : -48, -26 + bob, 0),
        x: body.y,
        y: body.x,
        z: body.z * -1,
      ),
      width,
      (queen ? 32 : 24) * scale,
      width * .95,
      abdomen,
      sides: sides,
      segmented: detail,
      gloss: 120,
    );
  }
  shell(-3, -25 + bob, 0, 17, queen ? 15 : 11, queen ? 14 : 10, color);
  shell(10, -26 + bob, 0, 11, 12, 11, color, n: detail ? 12 : 8);
  // Open the mandibles, lunge forward and close them on the downstroke.
  final bite = (biteAge / 12).clamp(0.0, 1.0);
  final lunge = sin(pi * bite);
  final gape = sin(pi * min(1, bite * 1.7));
  final head = soldier ? 21.0 : 16.0;
  final forward = 5 * lunge, dip = 7 * lunge;
  shell(30 + forward, -29 + bob + dip, 0, head, head * .91, head, color);
  for (final side in [-1.0, 1.0]) {
    final x = 30 + head * .38 + forward,
        y = -31 + bob + dip,
        z = side * head * .86;
    final eye = species == Species.bull ? 5.3 : 4.2;
    shell(
      x,
      y,
      z,
      eye,
      eye * 1.15,
      eye * .85,
      0xff180f0d,
      n: detail ? 12 : 6,
      gloss: 120,
    );
    if (detail) {
      shell(x + 1, y - 2, z + side * (eye * .67), 1, 1, 1, 0xfffffee5, n: 6);
    }
    final hinge = p(40 + forward, -23 + bob + dip, side * 8);
    final reach = (soldier || species == Species.bull ? 63.0 : 54.0) + forward;
    final jaw = p(
      reach,
      -20 + bob + dip,
      side * (7 + sin(time * .8) + 10 * gape),
    );
    final hook = p(reach + 3, -24 + bob + dip, side * (1 + 12 * gape));
    leg(hinge, jaw, 3.1, 1.7, dark);
    leg(jaw, hook, 1.7, .25, dark);
    if (detail) {
      for (var tooth = 0; tooth < 3; tooth++) {
        final base = jaw + (hinge - jaw) * (.18 + tooth * .24);
        leg(base, base + body.z * (-side * 3.5 * scale), 1.2, .15, dark);
      }
    }
    final sweep = sin(time * .91 + side * 2);
    final base = p(39 + forward, -37 + bob + dip, side * 7);
    final elbow = p(53, -54 + bob + 4 * sweep, side * (18 + 6 * sweep));
    final bend = p(67, -50 + bob, side * (27 + 9 * sweep));
    final tip = p(
      beetle ? 94 : 80,
      -39 + bob + sin(time + side) * 9,
      side * (31 + 13 * sweep),
    );
    leg(base, elbow, 1.35, 1.05, dark);
    leg(elbow, bend, 1.05, .83, dark);
    leg(bend, tip, .9, .6, dark);
    mesh.oval(
      Frame(tip),
      1.65 * scale,
      1.35 * scale,
      1.35 * scale,
      dark,
      sides: 6,
    );
  }
  if (queen) {
    // A small floating crown keeps queens easy to find in a crowded chamber.
    const gold = 0xffffc52d;
    shell(1, -61 + bob, 0, 10, 2.2, 10, gold);
    for (var i = 0; i < 5; i++) {
      final a = 2 * pi * i / 5;
      leg(
        p(1 + cos(a) * 6, -62 + bob, sin(a) * 6),
        p(1 + cos(a) * 10, -72 + bob, sin(a) * 10),
        4,
        .7,
        gold,
      );
    }
  }
}

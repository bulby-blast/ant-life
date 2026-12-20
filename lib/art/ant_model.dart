import 'dart:math';

import '../game/encounter.dart';
import '../game/nest.dart';
import '../game/pose.dart';
import 'mesh.dart';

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
  Spray spray = const Spray(Spray.duration),
  Scoop? scoop,
  bool looseSoil = false,
  bool portrait = false,
  double time = 0,
}) {
  final queen = caste == Caste.queen;
  final soldier = caste == Caste.army;
  final spider = visitor == Insect.spider;
  final beetle = visitor == Insect.beetle || visitor == Insect.roach;
  final bull = visitor == null && species == Species.bull;
  final house = visitor == null && species == Species.house;
  final weaver = visitor == null && species == Species.weaver;
  final depth = mesh.camera.project(body.origin).z;
  final detail = portrait || depth < mesh.camera.focal * 1.05;
  final macro =
      portrait || (visitor == null && queen && depth < mesh.camera.focal * .72);
  final sides = macro
      ? 28
      : detail
      ? 14
      : 8;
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
            Species.weaver => 0xffefa92d,
            Species.bull => 0xffcb4421,
            Species.house => 0xff503831,
          },
        };
  final abdomen = flash
      ? color
      : weaver
      ? 0xff92c832
      : bull
      ? 0xff241f21
      : house
      ? 0xff322827
      : beetle
      ? color
      : 0xff412124;
  const dark = 0xff361713;
  final limb = weaver
      ? 0xffca741a
      : bull
      ? 0xffa63919
      : house
      ? 0xff694837
      : dark;
  final legSpan = weaver
      ? 1.16
      : house
      ? .88
      : 1.0;
  final phase = stride * pi / (28 * scale);
  final pose = HeadPose(
    species: visitor == null ? species : Species.weaver,
    caste: caste,
    biteAge: biteAge,
    spray: spray,
    scoop: scoop,
  );
  final lunge = pose.lunge;
  final brace = spray.lift;
  final digging = scoop != null;
  final bob = digging
      ? 0.0
      : ((walking ? sin(phase * 2) * 1.1 : 0) + sin(time) * .45) * (1 - brace);
  final crouch = pose.crouch;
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

  void leg(Spot a, Spot b, double r, double s, int col) => mesh.rod(
    a,
    b,
    r * scale,
    s * scale,
    col,
    sides: portrait
        ? 10
        : detail
        ? 6
        : 4,
    cullBack: true,
  );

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
      final lift = walking && biteAge >= biteContact
          ? max(0.0, sin(swing))
          : 0.0;
      final hip = p(row * 7, -21 + bob + crouch, side * 6);
      final knee = p(
        row * 21 + cos(swing) * 4 - (portrait ? 8 : 0),
        -32 + bob - lift * 4,
        side * ((portrait ? 27 : 23) * legSpan + crouch),
      );
      final ankle = p(
        row * (portrait ? 39 : 32) + cos(swing) * 9 - (portrait ? 6 : 0),
        -5 - lift * 9,
        side * ((40 - row.abs() * 5) * legSpan + crouch),
      );
      final foot = p(
        row * (portrait ? 46 : 37) + cos(swing) * 9 - (portrait ? 5 : 0),
        -lift * 9,
        side * ((47 - row.abs() * 6) * legSpan + crouch),
      );
      leg(hip, knee, weaver ? 2 : 2.6, weaver ? 1.6 : 2.1, color);
      leg(knee, ankle, weaver ? 1.5 : 2, 1.1, limb);
      leg(ankle, foot, 1.2, .7, limb);
      if (detail) leg(foot, foot + body.z * (side * 4 * scale), .8, .25, dark);
      if (macro && !portrait) {
        mesh.shadow(
          foot + body.y * (lift * 9 * scale),
          7 * scale,
          0xab140c04,
          sides: 8,
        );
        // Fine bristles along the lower leg follow its moving joints.
        for (var j = 1; j < 6; j++) {
          final root = knee + (ankle - knee) * (j / 6);
          final end =
              root + body.z * (side * 3.2 * scale) + body.y * (1.5 * scale);
          leg(root, end, .32, .06, limb);
        }
      }
      if (detail) {
        mesh.oval(
          Frame(knee),
          2.7 * scale,
          2.7 * scale,
          2.7 * scale,
          limb,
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
    shell(-21, -24 + bob, 0, 11, 4, 4, visitor == null ? color : dark, n: 8);
    if (!house) shell(-23, -27 + bob, 0, 5, 7, 6, color, n: 10);
    if (bull) shell(-16, -28 + bob, 0, 5, 8, 6, color, n: 10);
    final width = (queen ? 21.0 : 15.0) * scale * (bull ? .86 : 1);
    final tail = spray.abdomen(body, scale, queen, bob);
    // A house ant's abdomen overhangs its waist. Keep the spray tip in place.
    final overlap = house ? 4 * scale : 0.0;
    mesh.oval(
      tail.shift(0, overlap, 0),
      width,
      (queen ? 32 : 24) * scale + overlap,
      width * .95,
      abdomen,
      frontColor: bull ? color : null,
      sides: sides,
      segmented: detail,
      gloss: 120,
    );
    if (spray.age >= 0 && spray.age < Spray.release) {
      final r = scale * (1 + 5 * brace);
      mesh.oval(
        Frame(spray.nozzle(tail, scale, queen)),
        r,
        r,
        r,
        0xffb7ed30,
        sides: 10,
        gloss: 155,
      );
    }
  }
  shell(-3, -25 + bob + crouch, 0, 17, queen ? 15 : 11, queen ? 14 : 10, color);
  shell(
    10,
    -26 + bob + crouch,
    0,
    11,
    12,
    11,
    color,
    n: portrait
        ? 24
        : detail
        ? 12
        : 8,
  );
  // Open the mandibles, lunge forward and close them on the downstroke.
  final gape = portrait ? .25 : pose.gape;
  final head = pose.radius;
  final forward = pose.forward;
  final dip = pose.dip;
  final longJaws = soldier || species == Species.bull;
  if (scoop != null && scoop.age < Scoop.release) {
    if (looseSoil) {
      for (var i = 0; i < Scoop.grains; i++) {
        soilParticle(
          mesh,
          scoop.looseGrain(body, scale, longJaws, i),
          Scoop.grainSize(i, scale),
          color: i.isEven ? 0xffffc26c : 0xffcd7433,
        );
      }
    } else {
      soilParticle(mesh, scoop.grain(body, scale, longJaws), 5 * scale);
    }
  }
  shell(30 + forward, -29 + bob + dip, 0, head, head * .91, head, color);
  for (final side in [-1.0, 1.0]) {
    final x = pose.eyeX, y = pose.eyeY + bob, z = side * head * .82;
    final eye = bull
        ? 6.1
        : house
        ? 3.1
        : 4.2;
    shell(
      x,
      y,
      z,
      eye,
      eye * 1.15,
      eye * .85,
      0xff180f0d,
      n: portrait
          ? 20
          : detail
          ? 12
          : 6,
      gloss: 120,
    );
    if (detail) {
      shell(x + 1, y - 2, z + side * (eye * .67), 1, 1, 1, 0xfffffee5, n: 6);
    }
    final hinge = p(40 + forward, -23 + bob + dip, side * 8);
    final reach = (longJaws ? 63.0 : 54.0) + forward;
    final jaw = p(
      reach,
      -20 + bob + dip,
      side * (7 + sin(time * .8) + 10 * gape),
    );
    final hook = p(reach + 3, -24 + bob + dip, side * (1 + 12 * gape));
    final jawColor = bull
        ? 0xffdda042
        : weaver
        ? 0xff9c5017
        : dark;
    leg(hinge, jaw, 3.1, 1.7, jawColor);
    leg(jaw, hook, 1.7, .25, jawColor);
    if (detail) {
      for (var tooth = 0; tooth < 3; tooth++) {
        final base = jaw + (hinge - jaw) * (.18 + tooth * .24);
        leg(base, base + body.z * (-side * 3.5 * scale), 1.2, .15, dark);
      }
    }
    // Pull the antennae out to the sides as the jaws snap shut.
    final sweep = portrait ? .78 : sin(time * .91 + side * 2);
    final base = p(39 + forward, -37 + bob + dip, side * 7);
    final elbow = p(
      53 + forward,
      (portrait ? -46 : -54) + bob + dip + 4 * sweep,
      side * (18 + 6 * sweep),
    );
    final bend = p(
      67 + forward - 10 * lunge,
      (portrait ? -44 : -50) + bob + dip * .85,
      side * (27 + 9 * sweep + 10 * lunge),
    );
    final tip = p(
      (beetle ? 94 : 80) - 20 * lunge,
      -39 + bob + dip * .6 + sin(time + side) * 9,
      side * (31 + 13 * sweep + 22 * lunge),
    );
    leg(base, elbow, 1.35, 1.05, limb);
    if (macro) {
      // The distal segments form a flexible, slightly curved feeler.
      var last = elbow;
      for (var j = 1; j <= 10; j++) {
        final t = j / 10;
        final next =
            elbow * ((1 - t) * (1 - t)) +
            bend * (2 * t * (1 - t)) +
            tip * (t * t);
        leg(last, next, 1.13 - .18 * t, .68, j < 7 ? limb : dark);
        last = next;
      }
    } else {
      leg(elbow, bend, 1.05, .83, limb);
      leg(bend, tip, .9, .6, dark);
    }
    mesh.oval(
      Frame(tip),
      1.65 * scale,
      1.35 * scale,
      1.35 * scale,
      dark,
      sides: 6,
    );
  }
  if (queen && !portrait) {
    // A small floating crown keeps queens easy to find in a crowded chamber.
    const gold = 0xffffc52d;
    final crown = 1 + 17 * brace;
    shell(crown, -61 + bob, 0, 10, 2.2, 10, gold);
    for (var i = 0; i < 5; i++) {
      final a = 2 * pi * i / 5;
      leg(
        p(crown + cos(a) * 6, -62 + bob, sin(a) * 6),
        p(crown + cos(a) * 10, -72 + bob, sin(a) * 10),
        4,
        .7,
        gold,
      );
    }
  }
}

void soilParticle(
  Mesh mesh,
  Spot p,
  double size, {
  int color = 0xffe69d55,
  double rotation = 0,
}) {
  final angle = size * 14.3 + rotation;
  final axis = Spot(cos(angle), 0, sin(angle));
  final frame = Frame(p, x: axis, z: axis.cross(const Spot(0, 1)));
  final width = 1.2 + .22 * sin(size * 7);
  mesh.oval(
    frame,
    size * width,
    size * .85,
    size,
    color,
    sides: 7,
    stone: true,
    gloss: 18,
  );
  if (size > 3 && mesh.camera.visible(p, size * 2)) {
    mesh.oval(
      frame.shift(.54 * size, -.29 * size, .13 * size),
      size * .72,
      size * .65,
      size * .73,
      tint(color, 1.09),
      sides: 6,
      stone: true,
      gloss: 22,
    );
  }
}

/// The jaws turn with the head. Leave a clear gap to aim between the tips.
void mandibles(Mesh mesh, Species species) {
  final cam = mesh.camera;
  final pose = cam.head!;
  final long = cam.viewer!.caste == Caste.army || species == Species.bull;
  final reach = (long ? 63.0 : 54.0) - (pose.eyeX - pose.forward);
  final shell = switch (species) {
    Species.weaver => 0xffb95c16,
    Species.bull => 0xffe39a36,
    Species.house => 0xff573329,
  };
  final scale = .72 * cam.size.height / cam.focal;
  for (final side in [-1.0, 1.0]) {
    Spot point(double ahead, double down, double across) =>
        cam.eye +
        cam.forward * ahead +
        cam.down * (down * scale) +
        cam.right * (across * scale * side);
    final base = point(10, 12, 8);
    final bend = point(reach, 11, 7 + 8 * pose.gape);
    final tip = point(reach + 3, 7, 1 + 12 * pose.gape);
    mesh.rod(base, bend, 2.8 * scale, 1.65 * scale, shell, sides: 12);
    mesh.oval(Frame(bend), 1.66 * scale, 1.66 * scale, 1.66 * scale, shell);
    mesh.rod(bend, tip, 1.65 * scale, .14 * scale, shell, sides: 12);
    for (final t in [.25, .48]) {
      final tooth = bend + (tip - bend) * t;
      mesh.rod(
        tooth,
        tooth - cam.right * (side * 2.3 * scale),
        .83 * scale,
        .1 * scale,
        0xff512513,
      );
    }
  }
}

void feelers(Mesh mesh, int tick) {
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

import 'dart:math';

import 'health.dart';
import 'nest.dart';

enum Insect {
  beetle('Beetle', 1, 4, 2, false),
  scout('Wild ant', 1, 10, 1, false),
  raider('Raider ant', 3, 10, 4, true),
  ladybird('Ladybird', 1, 5, 3, false),
  caterpillar('Caterpillar', 2, 8, 5, false),
  spider('Jumping spider', 4, 16, 6, true),
  roach('Cockroach', 10, 42, 10, true);

  const Insect(
    this.title,
    this.minimum,
    this.strength,
    this.food,
    this.hostile,
  );
  final String title;
  final int minimum, strength, food;
  final bool hostile;
}

class Visitor with Health {
  Visitor(this.kind, this.fromRight, {this.origin = 600, this.z = 0});
  final Insect kind;
  final bool fromRight;
  final double origin, z;
  int age = 0;
  String get name => kind.title;
  @override
  int get maximum => kind.strength;
  bool get large => kind == Insect.roach;

  // Each shuffled round contains every visitor, starting with small prey.
  factory Visitor.spawn(int seed, int visit, Spot origin) {
    final random = Random(seed + visit);
    final round = Insect.values.toList()
      ..shuffle(Random(seed + (visit - 1) ~/ Insect.values.length));
    if (visit <= round.length && round.first.hostile) {
      round.insert(
        0,
        round.removeAt(round.indexWhere((kind) => !kind.hostile)),
      );
    }
    final kind = round[(visit - 1) % round.length];
    return Visitor(kind, random.nextBool(), origin: origin.x, z: origin.z);
  }

  Spot get at {
    final distance = max(0, (age - 390).abs() - 195) * 3.3;
    return ground(origin + (fromRight ? 1 : -1) * (110 + distance), z);
  }
}

class Shot {
  Shot(this.start, this.target);
  static const flight = 9;
  static const splash = 13;
  final Spot start, target;
  int age = 0;
  Spot position(num frame) {
    final t = (frame / flight).clamp(0.0, 1.0);
    return start + (target - start) * t - Spot(0, 200 * t * (1 - t));
  }
}

import 'dart:math';

import 'nest.dart';

enum Insect {
  beetle('Beetle', 1, 4, 2, false),
  scout('Wild ant', 1, 3, 1, false),
  raider('Raider ant', 3, 10, 4, true),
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

class Visitor {
  Visitor(this.kind, this.fromRight) : hp = kind.strength;
  final Insect kind;
  final bool fromRight;
  int hp;
  int age = 0;
  String get name => kind.title;
  int get maximum => kind.strength;
  bool get large => kind == Insect.roach;

  // Each shuffled round contains every visitor, starting with small prey.
  factory Visitor.spawn(int seed, int visit) {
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
    return Visitor(kind, random.nextBool());
  }

  Spot get at {
    final distance = max(0, (age - 390).abs() - 195) * 3.3;
    return Spot(600 + (fromRight ? 1 : -1) * (110 + distance), surface.y);
  }
}

class Shot {
  Shot(this.start, this.target);
  final Spot start, target;
  int age = 0;
  double get fraction => min(1, age / 12);
  Spot get at =>
      start + (target - start) * fraction - Spot(0, sin(pi * fraction) * 75);
}

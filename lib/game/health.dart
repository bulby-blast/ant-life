import 'dart:math';

/// Each drop stays on the creature it hit, even when the creature moves.
mixin Health {
  int get maximum;
  late int hp = maximum;
  bool get defeated => hp == 0;
  final acidHits = <int>[];

  void takeDamage(int amount) {
    hp = max(0, hp - amount);
    if (defeated) acidHits.clear();
  }

  // The impact does its own damage. Only count the five later pulses here.
  int acidDamage(int tick, int ticksPerSecond) {
    if (acidHits.isEmpty) return 0;
    var damage = 0;
    acidHits.removeWhere((hit) {
      final age = tick - hit;
      if (age > 0 && age % ticksPerSecond == 0) damage++;
      return age >= 5 * ticksPerSecond;
    });
    return damage;
  }
}

part of 'colony.dart';

extension Battle on Colony {
  bool get attacking => ants.any((a) => a.fighting);
  bool _near(Ant a, Visitor enemy) =>
      a.room == -1 && !stunned(a) && a.at.distanceTo(enemy.at) < 120;
  int get inReach =>
      bug == null ? 0 : ants.where((a) => a.fighting && _near(a, bug!)).length;

  void attack(Iterable<Ant> team, {bool manual = true}) {
    final enemy = bug;
    if (enemy == null) {
      say('No visitors yet.');
      return;
    }
    for (final ant in team) {
      ant.assign(Job(Duty.attack, -1, manual: manual), -1);
    }
    if (manual) {
      say(
        'Send ${enemy.kind.minimum} or more ants to catch this ${enemy.name.toLowerCase()}.',
      );
    }
  }

  void shoot(Iterable<Ant> team, Spot target) {
    if (tick < venomReady || team.isEmpty) return;
    for (final ant in team) {
      if (!stunned(ant)) shots.add(Shot(ant.at - const Spot(0, 22), target));
    }
    venomReady = tick + 4 * Colony.hz;
    cue = Cue.hit;
  }

  Spot _attackSpot(Ant ant, Visitor enemy) {
    final side = ant.id.isOdd ? -1 : 1;
    return enemy.at +
        Spot(side * (29.0 + ant.id % 5 * 13), -3.0 * (ant.id % 3));
  }

  void _battle() {
    if (tick >= nextVisitor) {
      bug = Visitor.spawn(seed, ++visits);
      nextVisitor =
          tick + 32 * Colony.hz + Random(seed + visits).nextInt(8 * Colony.hz);
      say('${bug!.name} spotted! Needs ${bug!.kind.minimum} ants.');
    }
    final enemy = bug;
    if (enemy != null && ++enemy.age >= 780) _depart();
    for (final shot in shots) {
      if (++shot.age < 12) continue;
      if (bug != null &&
          shot.target.distanceTo(bug!.at - const Spot(0, 18)) < 80) {
        _damage(3);
      }
    }
    shots.removeWhere((s) => s.age >= 12);
    if (bug == null || enemy == null || tick % Colony.hz != 0) return;
    final nearby = ants.where((a) => _near(a, enemy)).toList();
    final fighters = nearby.where((a) => a.fighting).toList();
    if (fighters.length >= enemy.kind.minimum) {
      _damage(fighters.fold(0, (n, a) => n + (a.caste == Caste.army ? 3 : 1)));
    } else if (enemy.kind.hostile &&
        nearby.isNotEmpty &&
        tick % (Colony.hz * 3) == 0) {
      final victim = nearby.first;
      victim.stunnedUntil = tick + Colony.hz;
      say('A bite! Your ant is dizzy for a second.');
    }
  }

  void _damage(int damage) {
    final enemy = bug!;
    // Even a volley cannot finish large prey without a team at the target.
    final minimum = enemy.kind.minimum;
    if (minimum > 1 && inReach < minimum) {
      say('Get $minimum ants close together to hunt this one.');
      return;
    }
    flash = tick;
    enemy.hp -= damage;
    if (enemy.hp <= 0) {
      victories++;
      food += enemy.kind.food;
      say('${enemy.name} caught! +${enemy.kind.food} food');
      cue = Cue.win;
      _depart();
    }
  }

  void _depart() {
    bug = null;
    for (final ant in ants.where((a) => a.fighting)) {
      ant.job = null;
      ant.go(capacity.first > 0 ? 0 : -1);
    }
  }
}

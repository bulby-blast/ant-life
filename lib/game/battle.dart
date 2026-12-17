part of 'colony.dart';

extension Battle on Colony {
  bool get attacking => ants.any((a) => a.fighting);
  bool _near(Ant a, Visitor enemy) =>
      a.room == -1 && !stunned(a) && a.at.distanceTo(enemy.at) < 120;
  int get inReach =>
      bug == null ? 0 : ants.where((a) => a.fighting && _near(a, bug!)).length;

  void attack(Iterable<Ant> team, {bool manual = true}) {
    final enemy = bug;
    if (enemy == null) return;
    for (final ant in team) {
      ant.assign(Job(Duty.attack, -1, manual: manual), -1);
    }
    if (manual) {
      say(
        'Send ${enemy.kind.minimum} or more ants to catch this ${enemy.name.toLowerCase()}.',
      );
    }
  }

  // A fixed strike bites the chosen spot. A moving target is followed by ID.
  void strike(Iterable<Ant> team, Spot point, {Ant? foe}) {
    final room = foe is Invader
        ? (foe.room < 0 ? invasion!.entry : foe.room)
        : -1;
    for (final ant in team) {
      ant.assign(Job(Duty.strike, room, target: point, foeId: foe?.id), room);
    }
    say(foe == null ? 'Heading in for a bite!' : 'Chasing the red ant!');
  }

  Ant? _foe(int id) {
    if (id > 0) return invasion?.squad.where((a) => a.id == id).firstOrNull;
    for (final nest in rivals) {
      for (final guard in nest.defenders) {
        if (guard.id == id) return guard;
      }
    }
    return null;
  }

  void _strike(Ant ant, Job job) {
    if (job.until > 0) {
      if (tick >= job.until) ant.job = null;
      return;
    }
    final id = job.foeId;
    final foe = id == null ? null : _foe(id);
    if (id != null && foe == null) {
      ant.job = null;
      return;
    }
    if (foe is Invader) {
      // Meet incoming attackers at the breach. Never walk through solid dirt.
      if (foe.room < 0 || foe.path.isNotEmpty) return;
      if (foe.room != ant.room) {
        ant.go(foe.room);
        return;
      }
    }
    final point = foe?.at ?? job.target!;
    final dist = ant.at.distanceTo(point);
    if (dist > 59) {
      if (ant.room < 0) {
        ant.walk(point, 8);
      } else {
        ant.step(point, 6);
      }
      return;
    }
    ant.face(point);
    ant.biteTick = tick;
    cue = Cue.hit;
    if (foe is Invader) {
      invasion?.squad.remove(foe);
      say('Raider driven off!');
    } else if (foe != null) {
      foe.stunnedUntil = tick + 3 * Colony.hz;
      say('Guard stunned for three seconds!');
    } else {
      _burstPod(point);
    }
    job.until = tick + 12;
  }

  void shoot(Iterable<Ant> team, Spot target) {
    if (tick < venomReady || team.isEmpty) return;
    final before = shots.length;
    for (final ant in team) {
      if (stunned(ant)) continue;
      ant.face(target);
      shots.add(Shot(ant.at - const Spot(0, 22), target));
    }
    if (shots.length == before) {
      say('Your ants are dizzy! Try again in a second.');
      return;
    }
    venomReady = tick + Colony.hz;
    cue = Cue.hit;
  }

  void _splash(Spot point) {
    if (point.y > ground(point.x, point.z).y + 50) {
      invasion?.squad.removeWhere((a) => a.at.distanceTo(point) < 105);
      return;
    }
    for (final nest in rivals) {
      for (final guard in nest.defenders) {
        if (point.distanceTo(guard.at.above(18)) < 68) {
          guard.stunnedUntil = tick + 2 * Colony.hz;
        }
      }
      if (point.distanceTo(nest.at.above(42)) <= 108) _damageNest(nest, 3);
    }
    _burstPod(point);
    if (bug != null && point.distanceTo(bug!.at - const Spot(0, 22)) <= 84) {
      _damage(3);
    }
  }

  void _burstPod(Spot point) {
    final index = ((point.x - firstPodX) / podSpacing).round();
    final row = (point.z / podSpacing).round();
    if (point.distanceTo(podCenter(index, row)) <= 60 &&
        openedPods.add((index, row))) {
      food += 2;
      say('Seed pod burst! +2 food');
    }
  }

  Spot _attackSpot(Ant ant, Visitor enemy) {
    final angle = ant.id * 2.4;
    return enemy.at + Spot(cos(angle) * 64, 0, sin(angle) * 64);
  }

  void _battle() {
    if (tick >= nextVisitor) {
      final explorer = ants
          .where((a) => a.exploring && a.room == -1)
          .firstOrNull;
      bug = Visitor.spawn(seed, ++visits, explorer?.at ?? surface);
      nextVisitor =
          tick + 32 * Colony.hz + Random(seed + visits).nextInt(8 * Colony.hz);
      say(
        '${bug!.name} spotted! Try Acid or send ${bug!.kind.minimum} into battle.',
      );
    }
    final enemy = bug;
    if (enemy != null && ++enemy.age >= 780) _depart();
    for (final shot in shots) {
      if (++shot.age == Shot.flight) _splash(shot.target);
    }
    shots.removeWhere((s) => s.age >= Shot.flight + Shot.splash);
    if (bug == null || enemy == null || tick % Colony.hz != 0) return;
    final nearby = ants.where((a) => _near(a, enemy)).toList();
    final fighters = nearby.where((a) => a.fighting).toList();
    for (final ant in fighters) {
      ant.biteTick = tick;
    }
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

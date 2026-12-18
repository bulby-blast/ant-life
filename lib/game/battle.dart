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
        if (guard.id == id && !guard.defeated) return guard;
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
    final reach = foe != null && foe is! Invader ? _guardReach(ant) : 59.0;
    if (dist > reach) {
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
      foe.takeDamage(Colony.biteDamage);
      if (foe.defeated) {
        invasion?.squad.remove(foe);
        say('Raider driven off!');
      }
    } else if (foe != null) {
      _hurtGuard(foe, Colony.biteDamage, stun: 3);
      say(foe.defeated ? 'Guard defeated!' : 'Guard bitten! −4 lives');
    } else {
      _burstPod(point);
    }
    job.until = tick + biteDuration;
  }

  void shoot(Iterable<Ant> team, Spot target) {
    if (tick < venomReady || team.isEmpty) return;
    final before = shots.length;
    for (final ant in team) {
      if (stunned(ant)) continue;
      ant.face(target);
      ant.sprayTick = tick;
      final body = bodyFrame(ant.at, ant.heading, !ant.underground);
      final scale = modelScale(ant, species);
      final queen = ant.caste == Caste.queen;
      const spray = Spray(Spray.release);
      final tail = spray.abdomen(body, scale, queen, 0);
      shots.add(
        Shot(spray.nozzle(tail, scale, queen), target)..age = -Spray.release,
      );
    }
    if (shots.length == before) {
      say('Your ants are dizzy! Try again in a second.');
      return;
    }
    venomReady = tick + Colony.hz;
  }

  void _hurtGuard(Ant guard, int damage, {int stun = 0}) {
    if (guard.defeated) return;
    guard.takeDamage(damage);
    if (guard.defeated) {
      guard.stunnedUntil = tick + Colony.restDelay;
    } else if (stun > 0) {
      guard.stunnedUntil = max(guard.stunnedUntil, tick + stun * Colony.hz);
    }
  }

  void _bitten(Ant ant, {int stunTicks = Colony.hz}) {
    ant.takeDamage(Colony.biteDamage);
    if (ant.defeated) {
      ant.job = null;
      ant.path.clear();
      ant.stunnedUntil = tick + Colony.restDelay;
      say('Your ${ant.caste.name} needs a rest. Back home in 10 seconds!');
    } else {
      ant.stunnedUntil = tick + stunTicks;
      say('Bite! −4 lives', duration: 1);
    }
    cue = Cue.hit;
  }

  void _splash(Spot point) {
    if (point.y > ground(point.x, point.z).y + 50) {
      final wave = invasion;
      if (wave == null) return;
      for (final raider in wave.squad) {
        if (raider.at.distanceTo(point) >= 105) continue;
        raider.acidHits.add(tick);
        raider.takeDamage(1);
      }
      wave.squad.removeWhere((a) => a.defeated);
      return;
    }
    for (final nest in rivals) {
      if (nest.captured) continue;
      for (final guard in nest.defenders) {
        if (!guard.defeated && point.distanceTo(guard.at.above(18)) < 68) {
          guard.acidHits.add(tick);
          _hurtGuard(guard, 1, stun: 2);
        }
      }
      if (point.distanceTo(nest.at.above(42)) <= 108) {
        nest.acidHits.add(tick);
        _damageNest(nest, 1);
      }
    }
    _burstPod(point);
    final enemy = bug;
    if (enemy != null && point.distanceTo(enemy.at.above(22)) <= 84) {
      enemy.acidHits.add(tick);
      _damage(1);
    }
  }

  void _acidPulses() {
    final damage = bug?.acidDamage(tick, Colony.hz) ?? 0;
    if (damage > 0) _damage(damage);
    final wave = invasion;
    if (wave != null) {
      for (final raider in wave.squad) {
        raider.takeDamage(raider.acidDamage(tick, Colony.hz));
      }
      wave.squad.removeWhere((a) => a.defeated);
    }
    for (final nest in rivals) {
      if (nest.captured) continue;
      for (final guard in nest.defenders) {
        final amount = guard.acidDamage(tick, Colony.hz);
        if (amount > 0) _hurtGuard(guard, amount);
      }
      final amount = nest.acidDamage(tick, Colony.hz);
      if (amount > 0) _damageNest(nest, amount);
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
    _acidPulses();
    for (final shot in shots) {
      if (++shot.age == 0) cue = Cue.hit;
      if (shot.age == Shot.flight) _splash(shot.target);
    }
    shots.removeWhere((s) => s.age >= Shot.flight + Shot.splash);
    if (bug == null || enemy == null || tick % Colony.hz != 0) return;
    final nearby = ants.where((a) => _near(a, enemy)).toList();
    final fighters = nearby.where((a) => a.fighting).toList();
    if (fighters.length >= enemy.kind.minimum) {
      for (final ant in fighters) {
        ant.biteTick = tick;
      }
      _damage(fighters.length * Colony.biteDamage);
    } else if (enemy.kind.hostile &&
        nearby.isNotEmpty &&
        tick % (Colony.hz * 3) == 0) {
      _bitten(nearby.first);
    }
  }

  void _damage(int damage) {
    final enemy = bug!;
    flash = tick;
    enemy.takeDamage(damage);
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

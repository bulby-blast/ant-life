part of 'colony.dart';

class Rival with Health {
  Rival(this.name, this.at, this.strength, this.queenId, List<Site> network) {
    for (var i = 0; i < guards; i++) {
      defenders.add(
        Ant(queenId + i + 1, -1, network: network)..at = patrol(i, 0),
      );
    }
  }

  // Negative IDs keep recruits separate from the egg sequence.
  final int queenId;
  int get workers => guards + 1; // Surface guards plus the underground digger.
  int get digPercent => progress * 100 ~/ digTime;
  // Newly hatched ants stay underground until they are sent on a raid.
  static const broodLimit = 16;
  int reserve = 0;
  // A queen can lay several batches before the first one hatches.
  final eggDeadlines = <int>[];
  int get eggs => eggDeadlines.length;
  late int layAt = Colony.hz + (-queenId ~/ 10) % 5 * 9;
  int get population => workers + 1 + reserve;
  final defenders = <Ant>[];
  bool alert = false;
  int biteReady = 0;

  Spot patrol(int i, int tick) {
    final angle = 2 * pi * i / guards + tick / 48;
    return ground(at.x + cos(angle) * 80, at.z + sin(angle) * 80);
  }

  // These room numbers belong only to this rival until the nest is won.
  static const digTime = 15 * Colony.hz;
  late final tunnels = [
    Site(at.above(-155), -1),
    Site(at.above(-155) + const Spot(0, 70, 232), 0),
  ];
  int progress = 0;
  double get radius => 200 + min(5, tunnels.length - 2) * 20.0;

  bool threatens(Ant ant) {
    if (captured || ant.defeated || ant.room >= 0) return false;
    final delta = ant.at - at;
    return delta.x * delta.x + delta.z * delta.z <= radius * radius &&
        ant.at.y <= ground(ant.at.x, ant.at.z).y + 2;
  }

  // Grow two winding branches at different depths for each nest.
  Site get nextRoom {
    final i = tunnels.length;
    final parent = i < 4 ? 0 : i - 2;
    final turn = sin(queenId * 1.23 + i * .69) * .46;
    final angle =
        (i.isEven ? pi : 0) +
        turn +
        (at.z > 0 ? 1 : -1) * (i.isEven ? -.45 : .45);
    final step = Spot(248 * cos(angle), 28, 248 * sin(angle));
    return Site(tunnels[parent].at + step, parent);
  }

  Spot get digTip {
    final goal = nextRoom;
    final start = tunnels[goal.parent].at;
    return start + (goal.at - start) * (progress / digTime);
  }

  void excavate(int ticks) {
    progress += ticks;
    while (progress >= digTime) {
      tunnels.add(nextRoom);
      progress -= digTime;
    }
  }

  final String name;
  final Spot at;
  final int strength;
  @override
  int get maximum => strength;
  int? room;
  int? diggingUntil;
  bool get captured => room != null;
  int get guards => strength ~/ 12 + 1;
  Spot get flag => at.above(105);
}

extension Territory on Colony {
  Ant recruitedQueen(Rival nest) =>
      ants.firstWhere((a) => a.id == nest.queenId);

  // Recruited workers dig the last section unless the player opens it first.
  void _finishLinks() {
    for (final nest in rivals) {
      if (nest.diggingUntil != null && tick >= nest.diggingUntil!) {
        openLink(nest);
      }
    }
  }

  void openLink(Rival nest) {
    if (nest.diggingUntil == null) return;
    walls.remove(nest.room);
    nest.diggingUntil = null;
    say('${nest.name} is connected! Follow the green arrow.');
    cue = Cue.dig;
  }

  void raid(Iterable<Ant> team, Rival nest) {
    if (team.isEmpty || nest.captured) return;
    final index = rivals.indexOf(nest);
    for (final ant in team) {
      final angle = ant.id * 2.4;
      final target = ground(
        nest.at.x + cos(angle) * 73,
        nest.at.z + sin(angle) * 73,
      );
      ant.assign(Job(Duty.raid, index, target: target), -1);
    }
    say('Raiding ${nest.name}! Hit the red flag with acid to help.');
  }

  // Measure from the feet to the jaws of both models, including the lunge.
  double _guardReach(Ant ant) => 40 + 54 * modelScale(ant, species);

  // A passing bite never replaces an order or sends an ant off on a chase.
  void _biteNearbyGuard(Ant ant) {
    if (ant.underground ||
        ant.defeated ||
        stunned(ant) ||
        tick - ant.sprayTick <= Spray.release ||
        tick - ant.biteTick < Colony.hz) {
      return;
    }
    // The sword, bug hunts and flag raids have their own chosen targets.
    final duty = ant.job?.duty;
    if (duty == Duty.strike || duty == Duty.attack || duty == Duty.raid) {
      return;
    }

    Ant? nearest;
    var closest = _guardReach(ant);
    for (final nest in rivals) {
      if (nest.captured) continue;
      for (final guard in nest.defenders) {
        if (guard.defeated) continue;
        final distance = ant.at.distanceTo(guard.at);
        if (distance < closest) {
          nearest = guard;
          closest = distance;
        }
      }
    }
    if (nearest == null) return;
    ant.face(nearest.at);
    ant.biteTick = tick;
    _hurtGuard(nearest, Colony.biteDamage);
    cue = Cue.hit;
  }

  void _defend(Rival nest) {
    final intruders = ants.where(nest.threatens).toList();
    if (!nest.alert && intruders.isNotEmpty) {
      say('${nest.name} guards spotted you! Leave the red ring or fight.');
    }
    nest.alert = intruders.isNotEmpty;
    final canBite = tick >= nest.biteReady;
    for (final (index, guard) in nest.defenders.indexed) {
      if (stunned(guard)) continue;
      if (guard.defeated) {
        guard.hp = guard.maximum;
        guard.at = nest.patrol(index, tick);
      }
      if (!nest.alert) {
        guard.walk(nest.patrol(index, tick), 5);
        continue;
      }
      final victim = intruders[index % intruders.length];
      // Approach from this side instead of running through the other ant.
      final offset = guard.at - victim.at;
      var angle = offset.magnitude < 1
          ? 2 * pi * index / nest.guards
          : atan2(offset.z, offset.x);
      final reach = _guardReach(victim);
      final gap = reach - 10;
      // If another guard got here first, sidestep around the victim.
      if (offset.magnitude < reach) {
        for (var i = 0; i < index; i++) {
          final other = nest.defenders[i];
          if (other.defeated || guard.at.distanceTo(other.at) >= 40) continue;
          angle += 7 / gap;
          break;
        }
      }
      final target = ground(
        victim.at.x + cos(angle) * gap,
        victim.at.z + sin(angle) * gap,
      );
      guard.walk(target, 7);
      guard.face(victim.at);
      if (canBite &&
          !stunned(victim) &&
          guard.at.distanceTo(victim.at) < reach - 4) {
        guard.biteTick = tick;
        _bitten(victim);
        nest.biteReady = tick + 3 * Colony.hz;
      }
    }
  }

  void _brood(Rival nest) {
    if (nest.eggs > 0 && tick >= nest.eggDeadlines.first) {
      final before = nest.eggs;
      nest.eggDeadlines.removeWhere((due) => tick >= due);
      final hatched = before - nest.eggs;
      if (nest.captured) {
        for (var i = 0; i < hatched; i++) {
          ants.add(Ant(nextRecruit--, nest.room!, network: sites));
        }
        say('${nest.name} eggs hatched! +$hatched workers');
      } else {
        nest.reserve += hatched;
      }
    }
    if (nest.captured || tick < nest.layAt) return;
    final space = Rival.broodLimit - nest.reserve - nest.eggs;
    if (space <= 0) return;
    nest.eggDeadlines.addAll(
      List.filled(min(4, space), tick + Colony.hatchDelay),
    );
    nest.layAt = tick + Colony.rechargeDelay;
  }

  void _raids() {
    for (final ant in ants) {
      _biteNearbyGuard(ant);
    }
    for (final (i, nest) in rivals.indexed) {
      _brood(nest);
      if (nest.captured) continue;
      nest.excavate(1);
      _defend(nest);
      if (tick % Colony.hz != 0) continue;
      final raiders = ants
          .where(
            (a) =>
                a.job?.duty == Duty.raid &&
                a.job!.room == i &&
                a.room < 0 &&
                !stunned(a) &&
                a.at.distanceTo(nest.at) < 125,
          )
          .toList();
      if (raiders.isEmpty) continue;
      for (final ant in raiders) {
        ant.biteTick = tick;
      }
      _damageNest(nest, raiders.length * Colony.biteDamage);
    }
  }

  void _damageNest(Rival nest, int damage) {
    if (nest.captured) return;
    nest.takeDamage(damage);
    if (nest.hp > 0) return;
    final index = rivals.indexOf(nest);
    capacity[0] = max(1, capacity[0]);
    digging[0] = 0;
    final previousSize = sites.length;
    final hall = connect(nest.tunnels.first.at);
    if (hall == previousSize) {
      walls.add(hall);
      nest.diggingUntil = tick + 12 * Colony.hz;
    }
    // Translate the rival tree into our room numbers, preserving its branches.
    final joined = [hall];
    for (final site in nest.tunnels.skip(1)) {
      joined.add(addRoom(site.at, joined[site.parent]));
    }
    nest.alert = false;
    nest.room = hall;
    for (final ant in ants) {
      if (ant.job?.duty == Duty.strike &&
          nest.defenders.any((guard) => guard.id == ant.job!.foeId)) {
        release(ant);
      }
      if (ant.job?.duty != Duty.raid || ant.job!.room != index) continue;
      // The raiders are already at this hill. Use its own entrance while
      // the workers are still digging the link back to the home colony.
      ant.job = Job(Duty.enter, hall);
      ant.stunnedUntil = tick;
    }
    final recruit = Ant(nest.queenId, joined[1], network: sites, royal: true);
    if (nest.eggs > 0) recruit.eggReadyAt = nest.layAt;
    ants.add(recruit);
    final diggerRoom = joined[nest.nextRoom.parent];
    ants.add(Ant(nest.queenId + nest.workers, diggerRoom, network: sites));
    for (final guard in nest.defenders) {
      guard
        ..room = hall
        ..at = center(hall)
        ..hp = guard.maximum
        ..acidHits.clear()
        ..stunnedUntil = 0;
      ants.add(guard);
    }
    nest.defenders.clear();
    if (invasion?.source == index) {
      nest.reserve += invasion!.squad.length;
      _endInvasion();
    }
    final recruits = nest.workers + nest.reserve;
    for (var i = 0; i < nest.reserve; i++) {
      ants.add(Ant(nextRecruit--, joined[i % joined.length], network: sites));
    }
    nest.reserve = 0;
    cue = Cue.win;
    say(
      '${nest.name} joined! +$recruits workers and +1 queen. Tap the green arrow.',
      duration: 5,
    );
  }
}

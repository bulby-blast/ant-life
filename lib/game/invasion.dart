part of 'colony.dart';

class Invader extends Ant {
  Invader(int id, List<Site> network) : super(id, -1, network: network);
  @override
  Caste get caste => Caste.army;
}

/// A rival digs from its hall into one of the player's open rooms. The squad
/// then has to follow the same room connections and walls as the player.
class Invasion {
  Invasion(this.source, this.entry, this.start);
  final int source, entry, start;
  final squad = <Invader>[];
  static const warning = Colony.hz * 5;
  static const duration = Colony.hz * 26;
}

extension UndergroundBattle on Colony {
  void _startInvasion() {
    if (capacity.first == 0 || !ants.any((a) => !a.defeated && a.room >= 0)) {
      return;
    }
    final open = capacity.asMap().keys.where((i) => capacity[i] > 0);
    // Rotate through the nests. Each attacks the closest open room.
    for (var offset = 0; offset < rivals.length; offset++) {
      final index = (nextAttacker + offset) % rivals.length;
      final nest = rivals[index];
      if (nest.captured || nest.reserve < 4) continue;
      final hall = nest.tunnels.first.at;
      final entry = open.reduce(
        (a, b) =>
            center(a).distanceTo(hall) < center(b).distanceTo(hall) ? a : b,
      );
      final wave = Invasion(index, entry, tick);
      final count = min(4, 1 + nest.reserve ~/ 6);
      for (var i = 0; i < count; i++) {
        final raider = Invader(i + 1, sites)..at = nest.tunnels[1].at;
        wave.squad.add(raider);
      }
      nest.reserve -= count;
      invasion = wave;
      nextAttacker = (index + 1) % rivals.length;
      say(
        '${nest.name} is tunnelling in! Tap Defend to send your team.',
        duration: 5,
      );
      return;
    }
  }

  void _endInvasion() {
    for (final ant in ants) {
      if (ant.job?.duty == Duty.defend ||
          (ant.job?.duty == Duty.strike && ant.job!.room >= 0)) {
        release(ant);
      }
    }
    invasion = null;
    nextInvasion = tick + 28 * Colony.hz;
  }

  void defend(Iterable<Ant> team) {
    final wave = invasion;
    if (wave == null) return;
    final room = wave.entry;
    for (final ant in team) {
      final target =
          center(room) +
          Spot(32 * cos(ant.id * 2.4), 0, 32 * sin(ant.id * 2.4));
      ant.assign(Job(Duty.defend, room, target: target), room);
    }
  }

  void _undergroundBattle() {
    if (invasion == null && tick >= nextInvasion && tick % Colony.hz == 0) {
      _startInvasion();
    }
    final wave = invasion;
    if (wave == null) return;
    final source = rivals[wave.source];
    final age = tick - wave.start;
    if (age >= Invasion.duration || wave.squad.isEmpty) {
      say('${source.name} raid over! Your nest is safe.');
      _endInvasion();
      return;
    }
    final hall = source.tunnels.first.at;
    for (final raider in wave.squad) {
      final travel = age - (raider.id - 1) * 14;
      if (travel < 0) continue;
      if (raider.room < 0) {
        if (travel < Invasion.warning) {
          raider.step(hall, 5);
        } else if (raider.step(center(wave.entry), 7)) {
          raider.room = wave.entry;
        }
        continue;
      }
      if (raider.path.isNotEmpty) {
        final next = raider.path.first;
        if (walls.contains(max(next, raider.room))) continue;
        // A team ordered to attack can meet the raider halfway along the
        // same passage. Nearby parallel tunnels remain separate.
        final interceptor = ants
            .where(
              (a) =>
                  a.job?.duty == Duty.strike &&
                  a.job?.foeId == raider.id &&
                  !stunned(a) &&
                  a.room == next &&
                  a.path.firstOrNull == raider.room &&
                  a.at.distanceTo(raider.at) <= 59,
            )
            .firstOrNull;
        if (interceptor != null) {
          interceptor.face(raider.at);
          interceptor.biteTick = tick;
          interceptor.job = null;
          raider.takeDamage(Colony.biteDamage);
          cue = Cue.hit;
          continue;
        }
        if (raider.step(center(next), 5)) raider.room = raider.path.removeAt(0);
        continue;
      }
      final nearby = ants
          .where(
            (a) =>
                !a.defeated &&
                a.room == raider.room &&
                a.at.distanceTo(raider.at) < 125,
          )
          .toList();
      if (nearby.isEmpty) {
        final target = queen.room >= 0 && !queen.defeated
            ? queen
            : ants.where((a) => !a.defeated && a.room >= 0).firstOrNull;
        if (target != null && target.room != raider.room) {
          raider.path.addAll(route(raider.room, target.room, sites).skip(1));
        } else {
          raider.step(center(raider.room), 4);
        }
        continue;
      }
      final victim = nearby[(raider.id - 1) % nearby.length];
      final angle = raider.id * 2.4;
      raider.step(victim.at + Spot(36 * cos(angle), 0, 36 * sin(angle)), 5);
      raider.face(victim.at);
      if (age % Colony.hz != 0 || victim.at.distanceTo(raider.at) > 70) {
        continue;
      }
      // One bite per defender per second, even when several raiders are close.
      // A direct sword order handles its own bite in _strike.
      for (final fighter in nearby) {
        if (stunned(fighter) ||
            fighter.job?.duty == Duty.strike ||
            tick - fighter.biteTick < Colony.hz ||
            fighter.at.distanceTo(raider.at) > 70) {
          continue;
        }
        fighter.face(raider.at);
        fighter.biteTick = tick;
        raider.takeDamage(Colony.biteDamage);
        cue = Cue.hit;
        if (raider.defeated) break;
      }
      if (!raider.defeated && !stunned(victim)) {
        raider.biteTick = tick;
        // Leave time to move or spray acid between one-second exchanges.
        _bitten(victim, stunTicks: Colony.hz ~/ 3);
      }
    }
    wave.squad.removeWhere((a) => a.defeated);
  }
}

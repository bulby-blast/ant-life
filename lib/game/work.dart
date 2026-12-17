part of 'colony.dart';

/// Orders belong to individual ants. Builders share the progress at their site.
extension Work on Colony {
  bool get hasRoom => capacity.asMap().keys.any(available);
  bool get canCarry => capacity.asMap().keys.any(canMoveTo);
  bool canMoveTo(int i) => available(i) && eggs.any((e) => e.room != i);
  bool available(int room) {
    if (capacity[room] == 0) return false;
    if (capacity[room] == 2 &&
        ants.any((a) => a.job?.duty == Duty.dig && a.job!.room == room)) {
      return false;
    }
    final incoming = ants
        .where((a) => a.job?.egg != null && a.job!.room == room)
        .length;
    return capacity[room] > eggs.where((e) => e.room == room).length + incoming;
  }

  bool canDig(int i) =>
      capacity[i] == 0 && (i == 0 || capacity[sites[i].parent] > 0);
  Spot excavation(int i) {
    final start = center(sites[i].parent);
    return start + (center(i) - start) * (digging[i] / Colony.digTicks);
  }

  bool dig(Ant ant, int site, {bool manual = true}) {
    if (capacity[site] == 0 && !canDig(site)) return false;
    if (capacity[site] == 2 &&
        (eggs.any((e) => e.room == site) ||
            ants.any((a) => a.job?.egg != null && a.job!.room == site))) {
      say('Move the eggs before risking a cave-in.');
      return false;
    }
    ant.assign(
      Job(Duty.dig, site, manual: manual),
      capacity[site] == 0 ? sites[site].parent : site,
    );
    if (manual) cue = Cue.dig;
    return true;
  }

  bool carry(Ant ant, int site, {bool manual = true}) {
    if (ant.caste != Caste.worker || !available(site)) return false;
    final egg = eggs.reversed
        .where(
          (e) =>
              e.room != site &&
              (manual || (!e.moved && e.room == 0)) &&
              !ants.any((a) => a.job?.egg == e),
        )
        .firstOrNull;
    if (egg == null) return false;
    ant.assign(Job(Duty.carry, site, egg: egg, manual: manual), egg.room);
    return true;
  }

  void gather(Ant ant, Duty duty, {bool manual = true}) {
    assert(duty == Duty.food || duty == Duty.water);
    ant.assign(
      Job(duty, -1, target: duty == Duty.food ? berries : dew, manual: manual),
      -1,
    );
  }

  void release(Ant ant) {
    ant.job = null;
    ant.nextChoice = tick;
    ant.go(ant.room);
  }

  /// The surface is continuous. Underground, stay inside a dug chamber.
  bool move(List<Ant> team, Spot at) {
    var room = -1;
    var target = Spot(at.x.clamp(36.0, 1164.0), surface.y);
    if (at.y > surface.y + 32) {
      final open = capacity.asMap().keys.where((i) => capacity[i] > 0);
      if (open.isEmpty) return false;
      room = open.reduce(
        (a, b) => center(a).distanceTo(at) < center(b).distanceTo(at) ? a : b,
      );
      final delta = at - center(room);
      if (delta.x.abs() > 105 || delta.y.abs() > 86) return false;
      target =
          center(room) +
          Spot(delta.x.clamp(-42.0, 42.0), delta.y.clamp(-16.0, 16.0));
    }
    for (final (index, ant) in team.indexed) {
      final spread = min(16.0, 72 / max(1, team.length - 1));
      final end = target + Spot((index - (team.length - 1) / 2) * spread, 0);
      ant.assign(Job(Duty.move, room, target: end), room);
    }
    return true;
  }

  void _work(Ant ant, Job job) {
    switch (job.duty) {
      case Duty.food:
      case Duty.water:
        _forage(ant, job);
      case Duty.move:
        if (ant.step(job.target!, 5)) {
          if (job.until == 0) job.until = tick + Colony.hz * 2;
          if (tick >= job.until) ant.job = null;
        }
      case Duty.attack:
        if (bug == null) {
          ant.job = null;
        } else {
          ant.step(_attackSpot(ant, bug!), 6);
        }
      case Duty.carry:
        if (!job.loaded) {
          job.loaded = true;
          ant.go(job.room);
        } else {
          job.egg!
            ..room = job.room
            ..moved = true;
          ant.job = null;
          if (job.manual) say('Egg moved safely.');
        }
      case Duty.dig:
        _build(ant, job.room);
    }
  }

  void _forage(Ant ant, Job job) {
    if (!job.loaded) {
      if (!ant.step(job.target!, 5)) return;
      job.loaded = true;
      ant.go(ant == queen && capacity.first > 0 ? 0 : queen.room);
      return;
    }
    if (ant != queen) {
      if (ant.room != queen.room) {
        ant.go(queen.room);
        return;
      }
      if (queen.path.isNotEmpty || !ant.step(queen.at, 6)) return;
    }
    if (job.duty == Duty.food) {
      food += 2;
    } else {
      water += 2;
    }
    if (job.manual) {
      say(
        job.duty == Duty.food
            ? 'Queen fed! +2 food'
            : 'Queen watered! +2 water',
      );
    }
    ant.job = null;
    cue = Cue.lay;
  }

  void _build(Ant ant, int i) {
    digging[i]++;
    if (capacity[i] == 0) ant.at = excavation(i);
    if (digging[i] < Colony.digTicks) return;
    digging[i] = 0;
    final collapse = capacity[i] == 2;
    capacity[i] = collapse ? 1 : capacity[i] + 1;
    for (final helper in ants) {
      if (helper.job?.duty == Duty.dig && helper.job!.room == i) {
        helper.job = null;
        if (helper.path.isEmpty) {
          helper.room = i;
          helper.at = center(i);
        } else {
          helper.go(i);
        }
      }
    }
    cue = Cue.dig;
    say(
      collapse
          ? 'Cave-in! Only one egg fits here now.'
          : capacity[i] == 1
          ? 'Chamber ready!'
          : 'Room for two eggs. Dig again and the roof caves in!',
    );
  }
}

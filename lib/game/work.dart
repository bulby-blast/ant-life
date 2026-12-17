part of 'colony.dart';

/// Orders belong to individual ants. Builders share the progress at their site.
extension Work on Colony {
  bool get hasRoom => capacity.asMap().keys.any(available);
  bool get canCarry => capacity.asMap().keys.any(canMoveTo);
  bool canMoveTo(int i) => available(i) && eggs.any((e) => e.room != i);
  bool available(int room) {
    if (capacity[room] == 0) return false;
    final incoming = ants
        .where((a) => a.job?.egg != null && a.job!.room == room)
        .length;
    return capacity[room] > eggs.where((e) => e.room == room).length + incoming;
  }

  bool canDig(int i) {
    if (capacity[i] > 0) return false;
    if (i == 0) return true;
    if (capacity[sites[i].parent] == 0) return false;
    // A freehand tunnel may already occupy a starter site.
    return !sites
        .skip(starterSites.length)
        .any((site) => site.at.distanceTo(center(i)) < 155);
  }

  Spot excavation(int i) {
    final start = center(sites[i].parent);
    return start + (center(i) - start) * (digging[i] / Colony.digTicks);
  }

  bool dig(Ant ant, int site, {bool manual = true}) {
    if (capacity[site] == 0 && !canDig(site)) return false;
    ant.assign(
      Job(Duty.dig, site, manual: manual),
      capacity[site] == 0 ? sites[site].parent : site,
    );
    if (site == 0 &&
        capacity.first == 0 &&
        ant.room == -1 &&
        (ant.at.x != surface.x || ant.at.z != 0)) {
      ant.path.add(-1);
    }
    if (manual) cue = Cue.dig;
    return true;
  }

  int connect(Spot at, {int? parent}) {
    final nearest = capacity
        .asMap()
        .keys
        .where((i) => capacity[i] > 0)
        .reduce(
          (a, b) =>
              center(a).distanceTo(at) <= center(b).distanceTo(at) ? a : b,
        );
    if (center(nearest).distanceTo(at) < 115) return nearest;
    return addRoom(at, parent ?? nearest);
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

  void returnHome(Iterable<Ant> team) {
    final inside = capacity.first > 0;
    for (final ant in team) {
      ant.job = null;
      if (inside) {
        ant.go(0);
      } else {
        // Even before digging, the starting point is home.
        ant.assign(Job(Duty.move, -1, target: surface), -1);
      }
    }
    if (team.any((a) => a.path.any(walls.contains))) {
      say('A wall is in the way. Dig through it to let your ants come home.');
    } else {
      say('Selected ants are heading home.');
    }
  }

  /// The surface is continuous. Underground, stay inside a dug chamber.
  bool move(List<Ant> team, Spot at, {bool explore = false}) {
    var room = -1;
    var target = ground(at.x, at.z);
    if (at.y > target.y + 32) {
      final open = capacity.asMap().keys.where((i) => capacity[i] > 0);
      if (open.isEmpty) return false;
      room = open.reduce(
        (a, b) => center(a).distanceTo(at) < center(b).distanceTo(at) ? a : b,
      );
      final delta = at - center(room);
      if (delta.magnitude > 115) return false;
      target =
          center(room) +
          Spot(delta.x.clamp(-42.0, 42.0), 0, delta.z.clamp(-42.0, 42.0));
    }
    for (final (index, ant) in team.indexed) {
      final radius = sqrt(index) * (room == -1 ? 46 : 12);
      final x = target.x + cos(index * 2.4) * radius;
      final z = target.z + sin(index * 2.4) * radius;
      final end = room == -1 ? ground(x, z) : Spot(x, target.y, z);
      final duty = explore && room == -1 ? Duty.explore : Duty.move;
      ant.assign(Job(duty, room, target: end), room);
    }
    return true;
  }

  void _work(Ant ant, Job job) {
    switch (job.duty) {
      case Duty.food:
      case Duty.water:
        _forage(ant, job);
      case Duty.roam:
        // Stay where the player stopped, even between rooms.
        return;
      case Duty.explore:
        ant.walk(job.target!, 5);
      case Duty.move:
        final arrived = job.room == -1
            ? ant.walk(job.target!, 5)
            : ant.step(job.target!, 5);
        if (arrived) {
          if (job.until == 0) job.until = tick + Colony.hz * 2;
          if (tick >= job.until) ant.job = null;
        }
      case Duty.defend:
        ant.step(job.target!, 5);
      case Duty.strike:
        _strike(ant, job);
      case Duty.raid:
        if (ant.walk(job.target!, 6)) ant.face(rivals[job.room].at);
      case Duty.attack:
        if (bug == null) {
          ant.job = null;
        } else {
          if (ant.walk(_attackSpot(ant, bug!), 6)) ant.face(bug!.at);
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
      if (!ant.walk(job.target!, 5)) return;
      job.loaded = true;
      ant.go(ant == queen && capacity.first > 0 ? 0 : queen.room);
      return;
    }
    if (ant != queen) {
      if (ant.room != queen.room) {
        ant.go(queen.room);
        return;
      }
      if (queen.path.isNotEmpty) return;
      final delivered = ant.room == -1
          ? ant.walk(queen.at, 6)
          : ant.step(queen.at, 6);
      if (!delivered) return;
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
    capacity[i]++;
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
      capacity[i] == 1
          ? 'Chamber ready!'
          : 'Wider chamber! ${capacity[i]} egg spots.',
    );
  }
}

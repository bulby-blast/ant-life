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
    if (i >= starterSites.length) return true;
    // A freehand tunnel may already occupy a starter site.
    return !sites
        .skip(starterSites.length)
        .any((site) => site.at.distanceTo(center(i)) < 155);
  }

  Spot excavation(int i) {
    final start = center(sites[i].parent);
    return start + (center(i) - start) * (digging[i] / Colony.chamberGrains);
  }

  bool dig(Ant ant, int site, {bool manual = true}) {
    if (ant.defeated || capacity[site] == 0 && !canDig(site)) return false;
    if (ant.job?.duty == Duty.dig && ant.job!.room == site) {
      ant.job!.scoopsLeft = null;
      return true;
    }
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
    if (ant.defeated || ant.caste != Caste.worker || !available(site)) {
      return false;
    }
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
      case Duty.enter:
        final hall = center(job.room);
        if (ant.at.x != hall.x || ant.at.z != hall.z) {
          ant.walk(ground(hall.x, hall.z), 6);
        } else if (ant.step(hall, 5)) {
          ant.room = job.room;
          ant.job = Job(Duty.roam, job.room);
        }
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
      case Duty.digWall:
        _build(ant, job);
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

  int grainsDug(Job job) =>
      job.duty == Duty.digWall || job.room < 0 ? job.grains : digging[job.room];

  void _toss(Ant ant, Job job) {
    final body = bodyFrame(ant.at, ant.heading, false);
    final scale = modelScale(ant, species);
    const scoop = Scoop(Scoop.release);
    final longJaws = ant.caste == Caste.army || species == Species.bull;
    final loose = job.scoopsLeft != null;
    final count = loose ? Scoop.grains : 1;
    for (var i = 0; i < count; i++) {
      final start = loose
          ? scoop.looseGrain(body, scale, longJaws, i)
          : scoop.grain(body, scale, longJaws);
      final number = grainsDug(job) * count + i;
      final side = (number + ant.id).isEven ? 1 : -1;
      final size = loose ? Scoop.grainSize(i, scale) : 5 * scale;
      final end = body.at(
        (-24 - 33 * sin(number * 2.4)) * scale,
        -size * .6,
        side * (72 + 16 * cos(number * 2.4)) * scale,
      );
      final floor = ant.room < 0
          ? (job.room < 0 ? job.target! : center(0)).y - size * .6
          : end.y;
      soil.add(SoilGrain(start, Spot(end.x, floor, end.z), tick, size));
    }
  }

  bool _approachDirt(Ant ant, Job job) {
    final i = job.room;
    if (job.blasting) {
      return job.scoopTick == 0 || ant.step(i < 0 ? job.target! : center(i), 9);
    }
    if (job.duty == Duty.digWall) {
      final mid = job.target!;
      final reach = 60 * modelScale(ant, species);
      final arrived = ant.step(mid + (center(ant.room) - mid).unit * reach, 5);
      ant.face(mid);
      return arrived;
    }
    if (job.scoopTarget case final next?) {
      return job.scoopTick == 0 || ant.step(next, 5);
    }
    if (i < 0) {
      final remaining = 1 - job.grains / Colony.chamberGrains;
      return ant.step(job.target!.above(150 * remaining), 5);
    }
    if (job.scoopsLeft != null && job.target != null) {
      return job.scoopTick == 0 || ant.step(job.target!, 5);
    }
    if (capacity[i] > 0) {
      final reach = max(0.0, 94 - 60 * modelScale(ant, species));
      final direction = Spot(cos(ant.heading), 0, sin(ant.heading));
      return ant.step(center(i) + direction * reach, 5);
    }
    final line = center(i) - center(sites[i].parent);
    final side = line.cross(up).unit;
    // Leave room beside the queen for helpers to work shoulder to shoulder.
    final offset = ant.id == 0 ? 0.0 : (ant.id.isEven ? -1 : 1) * 28.0;
    final arrived = ant.step(excavation(i) + side * offset, 5);
    ant.face(ant.at + line);
    return arrived;
  }

  void _build(Ant ant, Job job) {
    final i = job.room;
    final wall = job.duty == Duty.digWall;
    final goal = wall ? Colony.wallGrains : Colony.chamberGrains;
    final shared = !wall && i >= 0;
    if (wall && !walls.contains(i)) {
      ant.job = null;
      return;
    }
    if (job.waitingForGrain) return;
    // Hold still while gripping the grain. Take small steps into the space
    // it leaves while the grain is flying through the air.
    if (job.scoopTick == 0 || job.scoopTick >= Scoop.release) {
      final arrived = _approachDirt(ant, job);
      if (!arrived && job.scoopTick == 0) return;
      if (job.scoopTick >= Scoop.duration - 1 && !arrived) return;
    }
    job.scoopTick++;
    if (job.scoopTick == Scoop.grab && job.manual) cue ??= Cue.dig;
    if (job.scoopTick == Scoop.release && grainsDug(job) < goal) {
      _toss(ant, job);
      if (shared) {
        digging[i] = job.blasting ? goal : digging[i] + 1;
      } else {
        job.grains = job.blasting ? goal : job.grains + 1;
      }
    }
    if (job.scoopTick < Scoop.duration) return;
    job.scoopTick = 0;
    if (job.scoopsLeft case final remaining?) job.scoopsLeft = remaining - 1;
    if (i < 0 && ant.at.y <= ground(ant.at.x, ant.at.z).y) {
      ant.room = -1;
      ant.job = Job(Duty.roam, -1);
      say('Back on the surface!');
      return;
    }
    if (i < 0 &&
        ant.room >= 0 &&
        (ant.at.y - center(ant.room).y).abs() < .01 &&
        ant.at.distanceTo(center(ant.room)) <= 80) {
      ant.job = Job(Duty.roam, ant.room);
      return;
    }
    if (grainsDug(job) < goal) return;
    _finishDig(ant, job);
  }

  void _finishDig(Ant ant, Job job) {
    final i = job.room;
    cue = Cue.dig;
    if (job.duty == Duty.digWall) {
      walls.remove(i);
      ant.job = ant.path.isEmpty ? Job(Duty.roam, ant.room) : null;
      say('Wall dug out! Walk through the tunnel.');
      return;
    }
    if (i < 0) {
      capacity[0] = max(1, capacity[0]);
      ant.room = connect(job.target!);
      if (job.scoopTarget == null) ant.at = center(ant.room);
      ant.job = job.scoopsLeft == null ? null : Job(Duty.roam, ant.room);
      say('Tunnel ready!');
      return;
    }
    digging[i] = 0;
    capacity[i]++;
    for (final helper in ants) {
      if (helper.job?.duty == Duty.dig && helper.job!.room == i) {
        final handDug = helper.job!.scoopsLeft != null;
        helper.job = null;
        if (helper.path.isEmpty) {
          // A returning digger can finish while still near the entrance.
          if (!handDug ||
              helper.room < 0 ||
              helper.at.distanceTo(center(i)) <= 64) {
            helper.room = i;
          }
          if (handDug) helper.job = Job(Duty.roam, i);
        } else {
          helper.go(i);
        }
      }
    }
    say(
      capacity[i] == 1
          ? 'Chamber ready!'
          : 'Wider chamber! ${capacity[i]} egg spots.',
    );
  }
}

part of 'colony.dart';

extension Tunnels on Colony {
  static const levelDepth = 180.0;

  // A roaming ant remembers the other end while inside a passage. Its room
  // is always the nearer end, so a new order starts on the correct side.
  int? passage(Ant ant) {
    if (ant.roaming && ant.job!.room != ant.room) return ant.job!.room;
    return null;
  }

  int? doorway(int room, Spot direction) {
    if (room < 0) return null;
    var best = .92;
    int? result;
    for (final (i, site) in sites.indexed) {
      if (capacity[i] == 0 ||
          (site.parent != room && sites[room].parent != i)) {
        continue;
      }
      final delta = site.at - center(room);
      final alignment = direction.dot(Spot(delta.x, 0, delta.z).unit);
      if (alignment > best) {
        result = i;
        best = alignment;
      }
    }
    return result;
  }

  int? facingTunnel(Ant ant, Spot direction) {
    final other = passage(ant) ?? doorway(ant.room, direction);
    return other == null ? null : max(ant.room, other);
  }

  void _walkNest(Ant ant, Spot input) {
    final direction = input.unit;
    final here = center(ant.room);
    final radius = capacity[ant.room] > 1 ? 80.0 : 64.0;
    if (!ant.roaming) {
      final next = ant.path.firstOrNull;
      ant.path.clear();
      final inPassage =
          next != null && next >= 0 && ant.at.distanceTo(here) > radius;
      ant.job = Job(Duty.roam, inPassage ? next : ant.room);
    }
    ant.face(ant.at + direction);
    final other = passage(ant);
    if (other != null) {
      final there = center(other);
      final axis = there - here;
      final forward = direction.dot(Spot(axis.x, 0, axis.z).unit);
      if (forward.abs() < .25) {
        if (ant.at.distanceTo(here) <= radius) {
          ant.job = Job(Duty.roam, ant.room);
        }
        return;
      }
      if (forward > 0 && walls.contains(max(ant.room, other))) return;
      final arrived = ant.step(forward > 0 ? there : here, 5);
      if (ant.at.distanceTo(there) < ant.at.distanceTo(here)) {
        ant.job = Job(Duty.roam, ant.room);
        ant.room = other;
      }
      if (arrived) ant.job = Job(Duty.roam, ant.room);
      return;
    }
    final offset = ant.at + direction * 5 - here;
    final flat = Spot(offset.x, 0, offset.z);
    if (flat.magnitude <= radius) {
      ant.step(here + flat, 5);
      return;
    }
    // Slide along the wall until the ant lines up with the doorway.
    final exit = doorway(ant.room, direction);
    if (exit != null && !walls.contains(max(ant.room, exit))) {
      final delta = center(exit) - here;
      final mouth = here + Spot(delta.x, 0, delta.z).unit * radius;
      if (ant.step(mouth, 5)) ant.job = Job(Duty.roam, exit);
    } else {
      ant.step(here + flat.unit * radius, 5);
    }
  }

  void _toggleWall(Ant ant, int edge) {
    final joining = rivals
        .where((n) => n.room == edge && n.diggingUntil != null)
        .firstOrNull;
    if (joining != null) {
      openLink(joining);
      return;
    }
    if (walls.contains(edge)) {
      final mid = (center(edge) + center(sites[edge].parent)) * .5;
      // Keep a blocked route so the ant continues once the wall is gone.
      if (ant.path.isNotEmpty && max(ant.room, ant.path.first) != edge) {
        ant.path.clear();
      }
      ant.job = Job(Duty.digWall, edge, target: mid);
    } else {
      walls.add(edge);
      say('Wall built! Dig out three grains to reopen it.');
    }
    cue = Cue.dig;
  }

  // Space and Tunnel both take just one scoop. Holding the key never
  // queues more work. The shovel can still finish an entire chamber.
  void digStep(
    Ant ant, {
    required double heading,
    bool down = false,
    bool up = false,
    Spot sideways = const Spot(0, 0),
  }) {
    if (ant.defeated || ant.job?.blasting == true) return;
    if (down || up) {
      if (!_prepareVertical(ant, up: up, sideways: sideways)) return;
    } else if (ant.job?.digging != true) {
      tunnel(ant, heading: heading);
    }
    final job = ant.job;
    if (job == null || job.duty != Duty.dig || job.scoopTick != 0) return;
    if (job.room < 0) {
      if (job.scoopTarget != null && !up && !down) {
        // Space continues the last shaft towards its planned end.
        final left = Colony.chamberGrains - job.grains;
        job.scoopTarget = ant.at + (job.target! - ant.at) * (1 / left);
      }
      job.scoopsLeft = 1;
      return;
    }
    if (capacity[job.room] > 0 || sites[job.room].parent != ant.room) return;
    // Start at the ant's feet, even if it was standing on the chamber rim.
    final left = Colony.chamberGrains - digging[job.room];
    if (left <= 0) return;
    // Other diggers may already have cleared most of this passage. Never
    // sprint to the far end just because only one scoop is left.
    final towards = center(job.room) - ant.at;
    final step = towards.unit * min(45.0, towards.magnitude / left);
    ant.path.clear();
    ant.job = Job(Duty.dig, job.room, target: ant.at + step)..scoopsLeft = 1;
  }

  // Positive Y goes deeper. A diagonal adds one equal step across the screen.
  bool _prepareVertical(
    Ant ant, {
    bool up = false,
    Spot sideways = const Spot(0, 0),
    bool blast = false,
  }) {
    final current = ant.job;
    final diggingNow = current != null && current.digging;
    if (diggingNow && (!current.waitingForGrain || current.duty != Duty.dig)) {
      return false;
    }
    final at = ant.at;
    final groundHere = ground(at.x, at.z);
    if (up && at.y <= groundHere.y) {
      say('Already on the surface!');
      return false;
    }
    final straight = sideways.magnitude == 0;
    final room = ant.room;
    final branch = diggingNow ? current.room : null;
    // Keep the original entrance fixed for all ants sharing the nursery.
    if (room < 0 && !up && straight && at.x == surface.x && at.z == surface.z) {
      if (capacity.first == 0) {
        return dig(ant, 0);
      }
      ant.assign(Job(Duty.roam, 0), 0);
      return false;
    }

    final count = diggingNow ? grainsDug(current) : 0;
    final left = Colony.chamberGrains - count;
    final step =
        (sideways + Spot(0, up ? -1 : 1)) * (levelDepth / Colony.chamberGrains);
    var end = at + step * left.toDouble();
    if (blast && room >= 0) {
      end = Spot(at.x, max(end.y, center(room).y + levelDepth), at.z);
    }
    final top = ground(end.x, end.z);
    final next = at + step;
    // A turn can take the digger back into the room it just left.
    final returning =
        room >= 0 &&
        !blast &&
        (next.y - center(room).y).abs() < .01 &&
        next.distanceTo(center(room)) <= 80;
    if (room < 0 || returning || (up && end.y <= top.y)) {
      // A surface shaft doesn't have a shared room at its far end.
      final soil = ground(next.x, next.z);
      ant.path.clear();
      ant.job = Job(Duty.dig, -1, target: end.y <= top.y ? top : end)
        ..grains = count
        ..scoopTarget = next.y <= soil.y ? soil : next;
      return true;
    }

    if (branch != null && branch >= starterSites.length) {
      // Aim from the last scoop, so changing direction never pulls the ant
      // sideways towards the old end of an unfinished tunnel.
      sites[branch] = Site(end, room);
      return true;
    }
    for (final (i, site) in sites.indexed) {
      if (site.at.distanceTo(end) >= 115 || i == room) continue;
      if (capacity[i] > 0) {
        final linked = site.parent == room || sites[room].parent == i;
        if (linked &&
            site.at.distanceTo(end) <= 64 &&
            !walls.contains(max(room, i))) {
          // Travel through an open shaft without veering to the room centre.
          final landing = Spot(end.x, site.at.y, end.z);
          ant.assign(Job(Duty.roam, i, target: landing), i);
        } else {
          say('There’s already a room there.');
        }
        return false;
      }
      if (i >= starterSites.length &&
          site.parent == room &&
          site.at.distanceTo(end) < .01) {
        return dig(ant, i);
      }
    }
    final site = addRoom(end, room);
    capacity[site] = 0;
    return dig(ant, site);
  }

  void mobyBlast(Ant ant) {
    if (ant.defeated || !_prepareVertical(ant, blast: true)) return;
    ant.path.clear();
    ant.job!
      ..blasting = true
      ..scoopsLeft = 1;
  }

  void tunnel(Ant ant, {double? heading}) {
    if (ant.defeated || ant.job?.digging == true) return;
    final angle = heading ?? ant.heading;
    final direction = Spot(cos(angle), 0, sin(angle));
    final edge = facingTunnel(ant, direction);
    if (edge != null) {
      _toggleWall(ant, edge);
      return;
    }
    void enter(int room) {
      ant.job = null;
      ant.go(room);
    }

    ant.heading = angle;
    if (ant.room < 0) {
      final start = ground(ant.at.x, ant.at.z);
      if (start.distanceTo(surface) < 110) {
        if (capacity.first == 0) {
          dig(ant, 0);
        } else {
          enter(0);
        }
      } else {
        ant.path.clear();
        ant.job = Job(Duty.dig, -1, target: start.above(-150));
        cue = Cue.dig;
      }
      return;
    }
    final tip = center(ant.room) + direction * 285;
    final depth = max(tip.y, ground(tip.x, tip.z).y + 125);
    final target = Spot(tip.x, depth, tip.z);
    // Revisit an unfinished branch without opening it to walkers.
    for (final i in sites.asMap().keys) {
      if (center(i).distanceTo(target) >= 115) continue;
      if (capacity[i] > 0) {
        enter(i);
        return;
      }
      if (i >= starterSites.length && sites[i].parent == ant.room) {
        dig(ant, i);
        return;
      }
    }
    final site = addRoom(target, ant.room);
    capacity[site] = 0;
    dig(ant, site);
  }
}

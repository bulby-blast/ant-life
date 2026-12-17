part of 'colony.dart';

extension Tunnels on Colony {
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

  void _toggleWall(int edge) {
    final joining = rivals
        .where((n) => n.room == edge && n.diggingUntil != null)
        .firstOrNull;
    if (joining != null) {
      openLink(joining);
      return;
    }
    if (walls.remove(edge)) {
      say('Wall dug out! Walk through the tunnel.');
    } else {
      walls.add(edge);
      say('Wall built! Face it and press Space or tap Dig wall to reopen.');
    }
    cue = Cue.dig;
  }

  // Space and the tablet button share one action for digging and wall building.
  void tunnel(Ant ant, {double? heading}) {
    final angle = heading ?? ant.heading;
    final direction = Spot(cos(angle), 0, sin(angle));
    final edge = facingTunnel(ant, direction);
    if (edge != null) {
      _toggleWall(edge);
      return;
    }
    if (capacity.first == 0) {
      capacity[0] = 1;
      digging[0] = 0;
    }
    var room = ant.room;
    if (room < 0) {
      room = connect(ground(ant.at.x, ant.at.z).above(-150));
    } else {
      final tip = center(room) + direction * 285;
      final depth = max(tip.y, ground(tip.x, tip.z).y + 125);
      room = connect(Spot(tip.x, depth, tip.z), parent: room);
    }
    ant.path.clear();
    ant.job = null;
    ant.room = room;
    ant.at = center(room);
    ant.heading = angle;
    ant.nextChoice = tick + 3 * Colony.hz;
    cue = Cue.dig;
    say('Walk with the joystick or arrows. Space digs or walls off a passage.');
  }
}

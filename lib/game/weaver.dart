import 'dart:convert';
import 'dart:math';

import 'pose.dart' show Scoop;

typedef Cell = Point<int>;

enum Direction {
  right(Cell(1, 0)),
  down(Cell(0, 1)),
  left(Cell(-1, 0)),
  up(Cell(0, -1));

  const Direction(this.delta);
  final Cell delta;
}

class Walker {
  Walker(this.cell, this.facing) : from = cell;

  Cell cell;
  Cell from;
  Direction facing;
  int remaining = 0;

  void walk(Direction direction, int duration) {
    facing = direction;
    from = cell;
    cell += direction.delta;
    remaining = duration;
  }
}

class Egg {
  Egg(this.cell, this.hatchAt);
  final Cell cell;
  final int hatchAt;
}

class Acid {
  Acid(this.start, this.direction);
  final Cell start;
  final Direction direction;
  int age = 0;
  static const ticksPerCell = 8;
}

enum BurstKind { soil, acid, hatch }

class Burst {
  Burst(this.cell, this.kind, this.born);
  final Cell cell;
  final BurstKind kind;
  final int born;
  int get particles => kind == BurstKind.soil ? Scoop.grains : 16;
  int get duration => kind == BurstKind.soil ? 2 * WeaverNest.hz : 24;
}

class WeaverNest {
  static const hz = 50;
  static const hatchSeconds = 5;
  static const stride = 12;
  static const workerStride = 24;

  // Only dug cells take up space. Row zero sits just below the grass.
  final tunnels = <Cell>{
    const Cell(0, 0),
    for (var x = -2; x <= 2; x++) Cell(x, 1),
    const Cell(-2, 2),
    const Cell(-2, 3),
    const Cell(-3, 3),
  };
  final queen = Walker(const Cell(0, 1), Direction.down);
  final workers = <Walker>[];
  final eggs = <Egg>[];
  final shots = <Acid>[];
  final bursts = <Burst>[];
  final _random = Random(42);
  int tick = 0;
  int _micros = 0;
  Direction? _digNext;

  void lay() => eggs.add(Egg(queen.cell, tick + hatchSeconds * hz));

  void shoot() => shots.add(Acid(queen.cell, queen.facing));

  void dig({bool down = false}) {
    final direction = down ? Direction.down : queen.facing;
    if (queen.remaining > 0) {
      _digNext = direction;
    } else {
      _step(direction, dig: true);
    }
  }

  void steer(Direction direction) {
    queen.facing = direction;
    if (queen.remaining == 0) _step(direction);
  }

  void _step(Direction direction, {bool dig = false}) {
    final next = queen.cell + direction.delta;
    if (next.y < 0) return;
    if (dig && tunnels.add(next)) {
      bursts.add(Burst(next, BurstKind.soil, tick));
    }
    if (tunnels.contains(next)) queen.walk(direction, stride);
  }

  void advance(Duration elapsed, {Direction? move}) {
    const step = Duration.microsecondsPerSecond ~/ hz;
    _micros += elapsed.inMicroseconds;
    while (_micros >= step) {
      _micros -= step;
      tick++;
      bursts.removeWhere((b) => tick - b.born >= b.duration);
      if (move != null) queen.facing = move;
      if (queen.remaining > 0) queen.remaining--;
      if (queen.remaining == 0 && (move != null || _digNext != null)) {
        _step(_digNext ?? queen.facing, dig: _digNext != null);
        _digNext = null;
      }

      shots.removeWhere((shot) {
        shot.age++;
        if (shot.age % Acid.ticksPerCell != 0) return false;
        final distance = shot.age ~/ Acid.ticksPerCell;
        final hit = shot.start + shot.direction.delta * distance;
        if (hit.y < 0) return true;
        if (!tunnels.add(hit)) return distance >= 12;
        bursts.add(Burst(hit, BurstKind.acid, tick));
        return true;
      });

      for (final worker in workers) {
        if (worker.remaining > 0) {
          worker.remaining--;
        } else if (_random.nextInt(10) == 0) {
          final direction = Direction.values[_random.nextInt(4)];
          if (tunnels.contains(worker.cell + direction.delta)) {
            worker.walk(direction, workerStride);
          }
        }
      }
      while (eggs.isNotEmpty && eggs.first.hatchAt <= tick) {
        final cell = eggs.removeAt(0).cell;
        workers.add(Walker(cell, Direction.right));
        bursts.add(Burst(cell, BurstKind.hatch, tick));
      }
    }
  }

  String encode() => jsonEncode({
    'tunnels': [
      for (final p in tunnels) [p.x, p.y],
    ],
    'queen': [queen.cell.x, queen.cell.y, queen.facing.index],
    'workers': [
      for (final w in workers) [w.cell.x, w.cell.y],
    ],
    'eggs': [
      for (final e in eggs) [e.cell.x, e.cell.y, e.hatchAt - tick],
    ],
  });

  static WeaverNest decode(String data) {
    final map = jsonDecode(data) as Map<String, dynamic>;
    Iterable<List<int>> rows(String key) => (map[key] as List<dynamic>)
        .cast<List<dynamic>>()
        .map((r) => r.cast<int>());
    final q = (map['queen'] as List<dynamic>).cast<int>();
    final nest = WeaverNest();
    nest.tunnels
      ..clear()
      ..addAll(rows('tunnels').map((p) => Cell(p[0], p[1])));
    nest.queen
      ..cell = Cell(q[0], q[1])
      ..from = Cell(q[0], q[1])
      ..facing = Direction.values[q[2]];
    for (final w in rows('workers')) {
      nest.workers.add(Walker(Cell(w[0], w[1]), Direction.right));
    }
    for (final e in rows('eggs')) {
      nest.eggs.add(Egg(Cell(e[0], e[1]), e[2]));
    }
    return nest;
  }
}

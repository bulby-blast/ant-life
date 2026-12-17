import 'dart:math';

typedef Spot = Point<double>;

/// Positions in a 1200 by 700 slice. Each site connects to one parent.
class Site {
  const Site(this.at, this.parent);
  final Spot at;
  final int parent;
}

const surface = Spot(600, 215);
const sites = [
  Site(Spot(600, 341), -1),
  Site(Spot(352, 374), 0),
  Site(Spot(848, 374), 0),
  Site(Spot(600, 495), 0),
  Site(Spot(128, 450), 1),
  Site(Spot(1072, 450), 2),
  Site(Spot(342, 530), 1),
  Site(Spot(858, 530), 2),
];

Spot center(int id) => id == -1 ? surface : sites[id].at;

/// The shortest route on this tree meets at the first common ancestor.
List<int> route(int from, int to) {
  List<int> ancestors(int id) {
    final path = [id];
    while (id >= 0) {
      id = sites[id].parent;
      path.add(id);
    }
    return path;
  }

  final up = ancestors(from);
  final down = ancestors(to);
  while (up.length > 1 &&
      down.length > 1 &&
      up[up.length - 2] == down[down.length - 2]) {
    up.removeLast();
    down.removeLast();
  }
  return [...up, ...down.reversed.skip(1)];
}

enum Caste { queen, worker, army }

enum Species {
  weaver('Green weaver', 'Golden body, leaf-green abdomen', 1),
  bull('Bull ant', 'Big eyes and long jaws', 1.27),
  house('House ant', 'Tiny, glossy and dark brown', .69);

  const Species(this.title, this.description, this.scale);
  final String title;
  final String description;
  final double scale;
}

enum Duty { move, dig, carry, food, water, attack }

class Job {
  Job(this.duty, this.room, {this.target, this.egg, this.manual = true});
  final Duty duty;
  final int room;
  final Spot? target;
  final Egg? egg;
  final bool manual;
  bool loaded = false;
  int until = 0;
}

class Ant {
  Ant(this.id, this.room) : at = center(room);
  final int id;
  int room;
  Spot at;
  bool right = true;
  Job? job;
  int stunnedUntil = 0;
  int nextChoice = 0;
  bool get fighting => job?.duty == Duty.attack;

  void assign(Job next, int destination) {
    job = next;
    go(destination);
  }

  final path = <int>[];
  Caste get caste => id == 0
      ? Caste.queen
      : id % 5 == 0
      ? Caste.army
      : Caste.worker;

  void go(int destination) {
    path
      ..clear()
      ..addAll(route(room, destination));
  }

  bool step(Spot target, double distance) {
    final delta = target - at;
    if (delta.x.abs() > .1) right = delta.x > 0;
    if (delta.magnitude <= distance) {
      at = target;
      return true;
    }
    at += delta * (distance / delta.magnitude);
    return false;
  }
}

class Egg {
  Egg(this.id, this.room, this.due);
  final int id;
  int room;
  final int due;
  bool moved = false;
}

enum Landmark { pond, clover, mushroom, rock, flower, grass }

/// A location always gets the same feature, even after scrolling away.
Landmark landmark(int seed, int x, int y) {
  final hash = ((x * 73856093) ^ (y * 19349663) ^ seed) & 0x7fffffff;
  return Landmark.values[Random(hash).nextInt(Landmark.values.length)];
}

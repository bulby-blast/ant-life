import 'dart:math';

import 'health.dart';

/// World coordinates. X runs east, Z runs north, and Y increases underground.
class Spot {
  const Spot(this.x, this.y, [this.z = 0]);
  final double x, y, z;
  Spot operator +(Spot b) => Spot(x + b.x, y + b.y, z + b.z);
  Spot operator -(Spot b) => Spot(x - b.x, y - b.y, z - b.z);
  Spot operator *(double k) => Spot(x * k, y * k, z * k);
  Spot above(double height) => Spot(x, y - height, z);
  double dot(Spot b) => x * b.x + y * b.y + z * b.z;
  Spot cross(Spot b) =>
      Spot(y * b.z - z * b.y, z * b.x - x * b.z, x * b.y - y * b.x);
  double get magnitude => sqrt(dot(this));
  Spot get unit => this * (1 / max(.000001, magnitude));
  double distanceTo(Spot other) => (this - other).magnitude;
  @override
  bool operator ==(Object other) =>
      other is Spot && x == other.x && y == other.y && z == other.z;
  @override
  int get hashCode => Object.hash(x, y, z);
  @override
  String toString() => 'Spot($x, $y, $z)';
}

/// Each nest site connects to one parent beneath the entrance.
class Site {
  const Site(this.at, this.parent);
  final Spot at;
  final int parent;
}

const surface = Spot(600, 215);

/// The painter and the walking rules sample the same continuous hillside.
Spot ground(double x, [double z = 0]) {
  final d = x - surface.x;
  final hills =
      38 * sin(d / 260) * cos(z / 220) +
      46 * sin(z / 310) +
      14 * sin((d - z) / 123);
  final away = min(1.0, sqrt(d * d + z * z) / 460);
  return Spot(x, surface.y + hills * away, z);
}

const podSpacing = 900.0;
const firstPodX = 365.0;
Spot podCenter(int column, [int row = 0]) =>
    ground(firstPodX + column * podSpacing, row * podSpacing).above(30);

const starterSites = [
  Site(Spot(600, 341), -1),
  Site(Spot(352, 374, 70), 0),
  Site(Spot(848, 374, 70), 0),
  Site(Spot(600, 495, -160), 0),
  Site(Spot(128, 450, 155), 1),
  Site(Spot(1072, 450, 155), 2),
  Site(Spot(342, 530, -125), 1),
  Site(Spot(858, 530, -125), 2),
];

/// The shortest route on this tree meets at the first common ancestor.
List<int> route(int from, int to, [List<Site> sites = starterSites]) {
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

enum Caste {
  queen(30),
  worker(10),
  army(20);

  const Caste(this.lives);
  final int lives;
}

enum Species {
  weaver(
    'Green weaver',
    'Oecophylla smaragdina',
    'Golden body, leaf-green abdomen',
    1,
    ['green tree ant', 'green weaver ant', 'weaver ant', 'asian weaver ant'],
  ),
  bull('Bull ant', 'Myrmecia gulosa', 'Big eyes and long jaws', 1.27, [
    'red bull ant',
    'giant bull ant',
    'giant red bull ant',
    'bulldog ant',
  ]),
  house('House ant', 'Tapinoma sessile', 'Tiny, glossy and dark brown', .69, [
    'odorous house ant',
  ]);

  const Species(
    this.title,
    this.scientificName,
    this.description,
    this.scale,
    this.aliases,
  );
  final String title;
  final String scientificName;
  final String description;
  final double scale;
  final List<String> aliases;

  /// A partial name only selects a queen if it points to one species.
  static Species? match(String input) {
    final query = input.trim().toLowerCase().replaceAll(RegExp(r'[-\s]+'), ' ');
    if (query.isEmpty) return null;
    final matches = values.where(
      (type) => [
        type.title.toLowerCase(),
        type.scientificName.toLowerCase(),
        ...type.aliases,
      ].any((name) => name.startsWith(query)),
    );
    return matches.length == 1 ? matches.first : null;
  }
}

enum Duty {
  move,
  roam,
  explore,
  dig,
  digWall,
  carry,
  food,
  water,
  attack,
  raid,
  enter,
  defend,
  strike,
}

class Job {
  Job(
    this.duty,
    this.room, {
    this.target,
    this.egg,
    this.foeId,
    this.manual = true,
  });
  final Duty duty;
  final int room;
  final Spot? target;
  final Egg? egg;
  // A guard or invader can move while our ants are chasing it.
  final int? foeId;
  final bool manual;
  bool loaded = false;
  int until = 0;
  int scoopTick = 0;
  // A shovel finishes the room. A hand scoop pauses at zero.
  int? scoopsLeft;
  // A hand-dug surface shaft also remembers where this scoop stops.
  Spot? scoopTarget;
  bool blasting = false;
  bool get waitingForGrain => scoopsLeft == 0;
  // Walls and shafts dug away from home have no shared chamber yet.
  int grains = 0;
  bool get digging => duty == Duty.dig || duty == Duty.digWall;
}

class Ant with Health {
  Ant(this.id, this.room, {this.network = starterSites, this.royal = false})
    : at = room < 0 ? surface : network[room].at;
  @override
  int get maximum => caste.lives;

  final List<Site> network;
  final bool royal;
  final int id;
  int room;
  Spot at;
  double heading = -.55;
  double stride = 0;
  Job? job;
  int stunnedUntil = 0;
  int eggReadyAt = 0;
  int idleEggTicks = 0;
  int biteTick = -100;
  int sprayTick = -100;
  bool get scooping =>
      job?.duty == Duty.digWall || job?.duty == Duty.dig && path.isEmpty;
  bool get underground =>
      room >= 0 || scooping || at.y > ground(at.x, at.z).y + 2;
  int nextChoice = 0;
  bool get fighting => job?.duty == Duty.attack;
  bool get roaming => job?.duty == Duty.roam;
  bool get exploring => job?.duty == Duty.explore;

  void assign(Job next, int destination) {
    if (defeated) return;
    // Steering changes the destination repeatedly while climbing out.
    final exiting = exploring && next.duty == Duty.explore && room >= 0;
    job = next;
    if (!exiting) go(destination);
  }

  final path = <int>[];
  Caste get caste => id == 0 || royal
      ? Caste.queen
      : id > 0 && id % 5 == 0
      ? Caste.army
      : Caste.worker;

  void go(int destination) {
    path.clear();
    if (defeated) return;
    // Surface orders go straight to the target. Only a trip underground
    // should start by walking back to the entrance.
    if (room == -1 && destination == -1) return;
    path.addAll(route(room, destination, network));
  }

  void face(Spot target) {
    final delta = target - at;
    if (delta.x.abs() + delta.z.abs() > .01) heading = atan2(delta.z, delta.x);
  }

  bool walk(Spot target, double distance) {
    final delta = Spot(target.x - at.x, 0, target.z - at.z);
    final length = delta.magnitude;
    face(target);
    stride += min(length, distance);
    final next = length <= distance ? target : at + delta * (distance / length);
    at = ground(next.x, next.z);
    return length <= distance;
  }

  bool step(Spot target, double distance) {
    final delta = target - at;
    face(target);
    stride += min(distance, delta.magnitude);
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

enum Landmark { tree, clover, mushroom, rock, flower, grass }

/// A location always gets the same feature, even after scrolling away.
Landmark landmark(int seed, int x, int z) {
  final hash = ((x * 73856093) ^ (z * 19349663) ^ seed) & 0x7fffffff;
  return switch ((hash ^ (hash >> 8)) % 16) {
    0 => Landmark.tree,
    < 4 => Landmark.mushroom,
    < 7 => Landmark.flower,
    < 10 => Landmark.rock,
    < 12 => Landmark.clover,
    _ => Landmark.grass,
  };
}

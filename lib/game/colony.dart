import 'dart:math';

import 'encounter.dart';
import 'health.dart';
import 'nest.dart';
import 'pose.dart';
import 'visit.dart';

part 'behaviour.dart';
part 'battle.dart';
part 'work.dart';
part 'tunnels.dart';
part 'territory.dart';
part 'invasion.dart';

enum Cue { dig, hatch, lay, hit, win }

/// Only advance reads elapsed time. All other rules use integer ticks.
class Colony {
  Colony(this.name, this.species, this.seed);
  static const hz = 30;
  static const biteDamage = 4;
  static const restDelay = 10 * hz;
  static const hatchSeconds = 60;
  static const rechargeSeconds = 25;
  static const idleEggSeconds = 5;
  static const rechargeDelay = rechargeSeconds * hz;
  static const hatchDelay = hatchSeconds * hz;
  static const goal = 25;
  static const chamberGrains = 8;
  static const wallGrains = 3;
  final soil = <SoilGrain>[];
  final String name;
  final Species species;
  final int seed;
  // Each tunnel is identified by its child room.
  final walls = <int>{};
  final sites = [...starterSites];
  final capacity = List.filled(starterSites.length, 0, growable: true);
  final digging = List.filled(starterSites.length, 0, growable: true);
  late final ants = [Ant(0, -1, network: sites)];
  static const outerNames = [
    'Fern',
    'Willow',
    'Flint',
    'Acorn',
    'Ash',
    'Mint',
    'Reed',
    'Briar',
    'Amber',
    'Moss',
    'Jade',
    'Rust',
    'Birch',
    'Dune',
    'Ivy',
  ];

  // Keep the original three indices and IDs for existing saves.
  Spot _outpost(int i) {
    final distance = i < 6 ? 1520.0 : 2740.0;
    final angle = i < 6 ? i * pi / 3 + .36 : (i - 6) * 2 * pi / 9;
    return ground(surface.x + cos(angle) * distance, sin(angle) * distance);
  }

  late final rivals = [
    Rival('Clover', ground(820, 445), 12, -10, sites),
    Rival('Ember', ground(35, -315), 24, -20, sites),
    Rival('Thorn', ground(1290, -230), 36, -30, sites),
    for (final (i, name) in outerNames.indexed)
      Rival(name, _outpost(i), 12 * (2 + i % 3), -40 - i * 10, sites),
  ];
  Spot center(int room) => room < 0 ? surface : sites[room].at;
  int addRoom(Spot at, int parent) {
    sites.add(Site(at, parent));
    capacity.add(1);
    digging.add(0);
    return sites.length - 1;
  }

  final eggs = <Egg>[];
  // Only the physical chamber persists. Visitors live on the room server.
  int? meetingRoom;
  final visitors = <int, ({String name, Species species})>{};
  int scoops = 0;
  int tick = 0;
  int _remainder = 0;
  int laid = 0;
  bool autoLay = true;
  int food = 3;
  int water = 3;
  Spot get berries => ground(140.0 + seed % 110);
  Spot get dew => ground(1050.0 - seed % 100);
  final openedPods = <(int, int)>{};
  int venomReady = 0;
  int victories = 0;
  Invasion? invasion;
  NestVisit? visit;
  int nextInvasion = 30 * hz;
  int nextAttacker = 0;
  int nextRecruit = -10000;
  int nextVisitor = 14 * hz;
  int visits = 0;
  int flash = -20;
  Visitor? bug;
  final shots = <Shot>[];
  String message = '';
  int messageUntil = 0;
  Cue? cue;

  Ant get queen => ants.first;
  Iterable<Ant> get queens => ants.where((a) => a.caste == Caste.queen);
  int get hatched => laid - eggs.length;
  bool get complete => hatched >= goal;
  bool get fed => food > 0 && water > 0;
  bool get canLay => canLayWith(queen);
  bool canLayWith(Ant mother) =>
      mother.caste == Caste.queen &&
      tick >= mother.eggReadyAt &&
      capacity.first > 0 &&
      (mother.job == null ||
          mother.exploring ||
          mother.roaming ||
          mother.job?.duty == Duty.defend) &&
      !stunned(mother);

  // Keep every fifth shell gold for an army ant.
  int queenAfter(int previous) {
    final gaps = [
      for (var n = 5; n <= 10; n++)
        if ((previous + n) % 5 != 0) n,
    ];
    return previous + gaps[Random(seed + previous).nextInt(gaps.length)];
  }

  late int nextQueen = queenAfter(0);

  bool stunned(Ant ant) => ant.stunnedUntil > tick;
  int get slots => capacity.fold(0, (sum, n) => sum + n);
  int get workers => ants.where((a) => a.caste == Caste.worker).length;
  int get army => ants.where((a) => a.caste == Caste.army).length;
  int seconds(int until) => max(0, ((until - tick) / hz).ceil());

  void say(String text, {int duration = 3}) {
    message = text;
    messageUntil = tick + duration * hz;
  }

  void advance(
    Duration elapsed, {
    Set<Ant> walkers = const {},
    Spot? direction,
  }) {
    _remainder += elapsed.inMicroseconds * hz;
    while (_remainder >= Duration.microsecondsPerSecond) {
      _remainder -= Duration.microsecondsPerSecond;
      _step(walkers, direction);
    }
  }

  void _step(Set<Ant> walkers, Spot? direction) {
    tick++;
    visit?.step(direction);
    soil.removeWhere((g) => tick - g.thrown >= 10 * hz);
    for (final ant in ants) {
      if (!ant.defeated || tick < ant.stunnedUntil) continue;
      ant.hp = ant.maximum;
      ant.room = capacity.first > 0 ? 0 : -1;
      ant.at = center(ant.room);
    }
    _hatch();
    _battle();
    _raids();
    _undergroundBattle();
    _finishLinks();
    for (final ant in ants) {
      if (ant.caste == Caste.queen) {
        _idleQueen(ant, steering: direction != null && walkers.contains(ant));
      }
      if (stunned(ant) || tick - ant.sprayTick <= Spray.release) continue;
      // Plant the feet until the jaws close, then resume the same order.
      if (ant.room < 0 && tick - ant.biteTick < biteContact) continue;
      if (direction != null &&
          walkers.contains(ant) &&
          ant.room >= 0 &&
          (ant.job?.digging != true || ant.job!.waitingForGrain)) {
        _walkNest(ant, direction);
      } else if (ant.path.isNotEmpty && ant.job?.duty != Duty.digWall) {
        final destination = ant.path.first;
        if (destination != ant.room &&
            walls.contains(max(ant.room, destination))) {
          continue;
        }
        final arrived = ant.room == -1 && destination == -1
            ? ant.walk(surface, 5)
            : ant.step(
                ant.roaming && ant.job!.target != null
                    ? ant.job!.target!
                    : center(destination),
                5,
              );
        if (arrived) {
          ant.room = ant.path.removeAt(0);
        }
      } else if (ant.job case final job?) {
        _work(ant, job);
      } else {
        _choose(ant);
      }
    }
  }

  void _idleQueen(Ant mother, {required bool steering}) {
    // Steering leaves a roam job behind so the queen stays where we stopped.
    // Only a stop in a chamber counts, never a pause halfway down a tunnel.
    if (!autoLay ||
        steering ||
        mother.room < 0 ||
        capacity[mother.room] == 0 ||
        mother.path.isNotEmpty ||
        (mother.job != null && (!mother.roaming || passage(mother) != null)) ||
        stunned(mother) ||
        tick - mother.sprayTick < Spray.duration) {
      mother.idleEggTicks = 0;
      return;
    }
    if (++mother.idleEggTicks >= idleEggSeconds * hz) {
      _lay(mother, automatic: true);
    }
  }

  bool lay([Ant? mother]) => _lay(mother ?? queen, automatic: false);

  bool _lay(Ant mother, {required bool automatic}) {
    if (!canLayWith(mother)) return false;
    if (fed) {
      food--;
      water--;
    }
    // A queen in an expansion can start her own nursery there.
    final local =
        mother.room >= starterSites.length ||
        mother != queen && mother.room >= 0;
    final room = local
        ? mother.room
        : capacity.asMap().keys.firstWhere(available, orElse: () => 0);
    eggs.add(Egg(++laid, room, tick + hatchDelay));
    mother.eggReadyAt = tick + rechargeDelay;
    mother.idleEggTicks = 0;
    if (!automatic) {
      mother.job = null;
      mother.go(room);
    } else if (tick < messageUntil) {
      // Don't cover an invasion warning or a hatch announcement.
      return true;
    }
    cue = Cue.lay;
    say(
      laid % 5 == 0
          ? 'An army egg! Watch for the gold shell.'
          : 'Egg laid! Hatches in ${hatchSeconds}s. Queen ready in ${rechargeSeconds}s.',
    );
    return true;
  }

  void _hatch() {
    var newQueen = false;
    while (eggs.isNotEmpty && tick >= eggs.first.due) {
      final egg = eggs.removeAt(0);
      for (final carrier in ants) {
        if (carrier.job?.egg == egg) {
          if (carrier.job!.loaded) egg.room = carrier.room;
          carrier.job = null;
        }
      }
      final royal = hatched == nextQueen;
      if (royal) {
        nextQueen = queenAfter(hatched);
        newQueen = true;
      }
      final ant = Ant(egg.id, egg.room, network: sites, royal: royal);
      ants.add(ant);
      cue = hatched == goal || newQueen ? Cue.win : Cue.hatch;
      say(
        newQueen
            ? 'A new queen hatched! Tap the crown to switch queens.'
            : hatched == goal
            ? 'You hatched $goal ants! Keep growing.'
            : ant.caste == Caste.army
            ? 'An army ant hatched!'
            : 'A worker hatched! Watch her help the queen.',
      );
    }
  }
}

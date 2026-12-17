import 'dart:math';

import 'encounter.dart';
import 'nest.dart';

part 'behaviour.dart';
part 'battle.dart';
part 'work.dart';

enum Cue { dig, hatch, lay, hit, win }

/// Only advance reads elapsed time. All other rules use integer ticks.
class Colony {
  Colony(this.name, this.species, this.seed);
  static const hz = 30;
  static const layDelay = 10 * hz;
  static const hatchDelay = 20 * hz;
  static const goal = 25;
  static const digTicks = 2 * hz;
  final String name;
  final Species species;
  final int seed;
  final capacity = List.filled(sites.length, 0);
  final digging = List.filled(sites.length, 0);
  final ants = [Ant(0, -1)];
  final eggs = <Egg>[];
  int tick = 0;
  int _remainder = 0;
  int laid = 0;
  int ready = 0;
  int food = 3;
  int water = 3;
  Spot get berries => Spot(140.0 + seed % 110, surface.y);
  Spot get dew => Spot(1050.0 - seed % 100, surface.y);
  int venomReady = 0;
  int victories = 0;
  int nextVisitor = 14 * hz;
  int visits = 0;
  int flash = -20;
  Visitor? bug;
  final shots = <Shot>[];
  String message = '';
  int messageUntil = 0;
  Cue? cue;

  Ant get queen => ants.first;
  bool get complete => ants.length > goal;
  bool get fed => food > 0 && water > 0;
  bool get canLay =>
      fed &&
      tick >= ready &&
      queen.job == null &&
      !stunned(queen) &&
      laid < goal &&
      hasRoom;
  bool stunned(Ant ant) => ant.stunnedUntil > tick;
  int get slots => capacity.fold(0, (sum, n) => sum + n);
  int get workers => ants.where((a) => a.caste == Caste.worker).length;
  int get army => ants.length - workers - 1;
  int seconds(int until) => max(0, ((until - tick) / hz).ceil());

  void say(String text, {int duration = 3}) {
    message = text;
    messageUntil = tick + duration * hz;
  }

  void advance(Duration elapsed) {
    _remainder += elapsed.inMicroseconds * hz;
    while (_remainder >= Duration.microsecondsPerSecond) {
      _remainder -= Duration.microsecondsPerSecond;
      _step();
    }
  }

  void _step() {
    tick++;
    _hatch();
    _battle();
    for (final ant in ants) {
      if (stunned(ant)) continue;
      if (ant.path.isNotEmpty) {
        if (ant.step(center(ant.path.first), 5)) {
          ant.room = ant.path.removeAt(0);
        }
      } else if (ant.job case final job?) {
        _work(ant, job);
      } else {
        _choose(ant);
      }
    }
  }

  bool lay() {
    if (!canLay) return false;
    food--;
    water--;
    final room = capacity.asMap().keys.firstWhere(available);
    eggs.add(Egg(++laid, room, tick + hatchDelay));
    ready = tick + layDelay;
    queen.go(room);
    cue = Cue.lay;
    say(
      laid % 5 == 0
          ? 'An army egg! Watch for the gold shell.'
          : 'Egg laid! It hatches in 20 seconds.',
    );
    return true;
  }

  void _hatch() {
    while (eggs.isNotEmpty && tick >= eggs.first.due) {
      final egg = eggs.removeAt(0);
      for (final carrier in ants) {
        if (carrier.job?.egg == egg) {
          if (carrier.job!.loaded) egg.room = carrier.room;
          carrier.job = null;
        }
      }
      final ant = Ant(egg.id, egg.room);
      ants.add(ant);
      cue = complete ? Cue.win : Cue.hatch;
      say(
        complete
            ? 'Colony complete! All $goal ants have hatched.'
            : ant.caste == Caste.army
            ? 'An army ant hatched!'
            : 'A worker hatched! Watch her help the queen.',
      );
    }
  }
}

import 'package:ant_life/game/colony.dart';
import 'package:ant_life/game/nest.dart';
import 'package:ant_life/game/save.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures.dart';

void main() {
  late Colony game;
  late Rival nest;
  void wait(int seconds) => game.advance(Duration(seconds: seconds));
  void approach(double distance) {
    final spot = ground(nest.at.x + distance, nest.at.z);
    game.queen.at = spot;
    game.move([game.queen], spot, explore: true);
  }

  setUp(() {
    game = Colony('Meadow', Species.bull, 16)..nextVisitor = 100000;
    nest = game.rivals.first;
  });

  test('A worker bites only the nearest guard and resumes walking', () {
    final worker = Ant(1, -1, network: game.sites)..at = nest.at;
    game.ants.add(worker);
    final far = nest.defenders.first;
    final near = nest.defenders.last;
    far.at = ground(nest.at.x + 55, nest.at.z);
    near.at = ground(nest.at.x, nest.at.z + 40);
    nest.biteReady = 999;
    game.move([worker], surface, explore: true);
    final order = worker.job;
    game.advance(const Duration(milliseconds: 100));
    expect(near.hp, 6);
    expect(far.hp, 10);
    expect(worker.heading, closeTo(1.57, .01));
    expect(worker.at, nest.at);
    expect(worker.hp, 10);
    game.advance(const Duration(milliseconds: 400));
    expect(
      worker.at.distanceTo(surface),
      lessThan(nest.at.distanceTo(surface)),
    );
    expect(worker.job, same(order));
    expect(nest.hp, nest.strength);
  });

  test('Automatic bites stay one second apart across a save', () {
    approach(100);
    nest.biteReady = 999;
    nest.defenders.last.stunnedUntil = 999;
    final guard = nest.defenders.first;
    game.advance(const Duration(milliseconds: 500));
    expect(guard.hp, 6);
    final copy = decodeColony(encodeColony(game));
    for (final colony in [game, copy]) {
      final target = colony.rivals.first.defenders.first;
      colony.advance(const Duration(milliseconds: 500));
      expect(target.hp, 6);
      colony.advance(const Duration(milliseconds: 34));
      expect(target.hp, 2);
      colony.advance(const Duration(seconds: 1));
      expect(target.defeated, isTrue);
      expect(colony.stunned(target), isTrue);
    }
    expect(encodeColony(copy), encodeColony(game));
  });

  test('Guards approaching from the same side spread out to bite', () {
    approach(150);
    final first = nest.defenders.first;
    final second = nest.defenders.last;
    wait(2);
    expect(first.at.distanceTo(second.at), greaterThan(35));
    for (final guard in nest.defenders) {
      expect(guard.at.distanceTo(game.queen.at), inInclusiveRange(95, 106));
    }
  });

  test('Only an active surface ant can bite a nearby guard', () {
    final guard = nest.defenders.first;
    approach(80);
    nest.biteReady = 999;
    game.queen.stunnedUntil = 8;
    game.ants.add(Ant(1, 0, network: game.sites)..at = guard.at);
    game.advance(const Duration(milliseconds: 200));
    expect(guard.hp, 10);
    game.advance(const Duration(milliseconds: 100));
    expect(guard.hp, 6);
    expect(game.ants.last.biteTick, isNegative);
  });

  test(
    'Guards chase explorers on sight, bite and return when they retreat',
    () {
      approach(nest.radius + 5);
      wait(2);
      expect(nest.alert, isFalse);
      expect(game.queen.stunnedUntil, 0);
      approach(nest.radius - 5);
      final guard = nest.defenders.first;
      final distance = guard.at.distanceTo(game.queen.at);
      game.advance(const Duration(milliseconds: 250));
      expect(nest.alert, isTrue);
      expect(guard.at.distanceTo(game.queen.at), lessThan(distance));
      wait(2);
      expect(game.queen.stunnedUntil, greaterThan(0));
      expect(game.queen.exploring, isTrue);
      expect(nest.hp, nest.strength);
      final lastBite = game.queen.stunnedUntil;
      game.move(
        [game.queen],
        ground(nest.at.x + 500, nest.at.z),
        explore: true,
      );
      wait(5);
      expect(nest.alert, isFalse);
      expect(game.queen.stunnedUntil, lastBite);
      expect(guard.at, nest.patrol(0, game.tick));
    },
  );

  test('Guards notice a worker but cannot bite through the ground', () {
    startInNest(game);
    final room = game.addRoom(nest.at.above(-350), 0);
    game.queen
      ..room = room
      ..at = game.center(room);
    wait(3);
    expect(nest.alert, isFalse);
    final scout = Ant(1, -1, network: game.sites)..at = nest.at;
    game.ants.add(scout);
    game.move([scout], nest.at, explore: true);
    wait(1);
    expect(nest.alert, isTrue);
    expect(scout.stunnedUntil, greaterThan(0));
    expect(game.queen.stunnedUntil, 0);
  });

  test('Rivals dig for themselves, expanding their patrol across a save', () {
    final radius = nest.radius;
    approach(radius + 10);
    wait(14);
    expect(nest.alert, isFalse);
    expect(nest.tunnels.length, 2);
    final copy = decodeColony(encodeColony(game));
    copy.advance(const Duration(seconds: 2));
    wait(2);
    expect(encodeColony(copy), encodeColony(game));
    expect(nest.radius, greaterThan(radius));
    expect(nest.alert, isTrue);
    expect(game.rivals.every((r) => r.tunnels.length == 3), isTrue);
    expect(game.slots, 0);
    expect(game.sites.length, starterSites.length);
    expect(game.ants, hasLength(1));
    expect(game.move([game.queen], nest.tunnels.last.at), isFalse);
  });

  test('Capture transfers only the defeated nest and ends hostile digging', () {
    wait(63);
    final guards = nest.defenders.toList();
    final young = nest.reserve;
    final rooms = nest.tunnels.toList();
    expect(rooms.length, 6);
    for (var i = 0; i < 4; i++) {
      game.shoot([game.queen], nest.at);
      wait(1);
    }
    // The last two points come from the next acid pulses.
    wait(1);
    expect(nest.captured, isTrue);
    expect(nest.defenders, isEmpty);
    expect(game.ants, containsAll(guards));
    expect(game.workers, guards.length + 1 + young);
    final hall = nest.room!;
    for (final (i, room) in rooms.indexed) {
      expect(game.center(hall + i), room.at);
      if (i > 0) expect(game.sites[hall + i].parent, hall + room.parent);
    }
    final progress = nest.progress;
    final other = game.rivals.last;
    final otherRooms = other.tunnels.length;
    final slots = game.slots;
    approach(20);
    wait(16);
    expect(game.queen.stunnedUntil, 0);
    expect(nest.alert, isFalse);
    expect(nest.progress, progress);
    expect(other.tunnels.length, greaterThan(otherRooms));
    expect(game.slots, slots);
    final copy = decodeColony(encodeColony(game));
    expect(copy.rivals.first.defenders, isEmpty);
    expect(copy.center(hall + 5), rooms.last.at);
  });

  test('A close encounter plays the same at 30 and 120 frames per second', () {
    approach(175);
    final copy = decodeColony(encodeColony(game));
    void simulate(Colony c, int fps) {
      for (var i = 0; i < 16 * fps; i++) {
        c.advance(
          Duration(microseconds: (i + 1) * 1000000 ~/ fps - i * 1000000 ~/ fps),
        );
      }
    }

    simulate(game, 30);
    simulate(copy, 120);
    expect(game.queen.stunnedUntil, greaterThan(0));
    expect(encodeColony(copy), encodeColony(game));
  });

  test('Acid stuns pursuing guards and the chase survives a reload', () {
    approach(150);
    wait(1);
    final guard = nest.defenders.first;
    game.shoot([Ant(1, -1)], guard.at);
    game.advance(const Duration(milliseconds: 550));
    expect(game.stunned(guard), isTrue);
    final copy = decodeColony(encodeColony(game));
    expect(copy.rivals.first.alert, isTrue);
    expect(copy.stunned(copy.rivals.first.defenders.first), isTrue);
    wait(4);
    copy.advance(const Duration(seconds: 4));
    expect(encodeColony(copy), encodeColony(game));
  });
}

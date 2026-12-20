import 'dart:convert';

import 'package:ant_life/game/colony.dart';
import 'package:ant_life/game/nest.dart';
import 'package:ant_life/game/pose.dart';
import 'package:ant_life/game/save.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures.dart';

void main() {
  late Colony game;
  setUp(() => game = Colony('Garden', Species.weaver, 12));

  test('Straight scoops keep X and Z fixed and stop between taps', () {
    startInNest(game);
    final start = game.queen.at;
    for (var i = 1; i <= Colony.chamberGrains; i++) {
      final before = game.queen.at;
      game.digStep(game.queen, heading: 0, down: true);
      game.advance(const Duration(seconds: 1));
      final end = game.queen.at;
      expect(end.x, start.x);
      expect(end.z, start.z);
      expect(end.distanceTo(before), lessThanOrEqualTo(45));
      expect(
        end.y,
        closeTo(start.y + Tunnels.levelDepth * i / Colony.chamberGrains, .001),
      );
      expect(game.slots, i == Colony.chamberGrains ? 2 : 1);
      game = decodeColony(encodeColony(game));
      game.advance(const Duration(seconds: 1));
      expect(game.queen.at, end);
    }
    game.digStep(game.queen, heading: 3.14159, up: true);
    game.advance(const Duration(seconds: 2));
    expect(game.queen.at, start);
    expect(game.slots, 2);
    expect(game.walls, isEmpty);
    expect(game.queen.job?.digging, isNot(true));
  });

  test('A short dig does not order a walk into an existing room', () {
    startInNest(game);
    final origin = game.queen.at;
    // A nearby room on another branch has no direct doorway here.
    final other = game.addRoom(origin + const Spot(0, 0, 285), 0);
    game.addRoom(origin + const Spot(0, Tunnels.levelDepth), other);
    game.queen.job = Job(Duty.roam, 0);
    game.digStep(game.queen, heading: 0, down: true);
    game.advance(const Duration(seconds: 2));
    expect(game.queen.at, origin);
    expect(game.soil, isEmpty);
    expect(game.walls, isEmpty);
  });

  test('Dig straight up out of the nursery, stopping at the surface', () {
    startInNest(game);
    game.queen.at += const Spot(31, 0, 15);
    final start = game.queen.at;
    for (var i = 0; i < Colony.chamberGrains && game.queen.room >= 0; i++) {
      final before = game.queen.at;
      game.digStep(game.queen, heading: .8, up: true);
      game.advance(const Duration(milliseconds: 250));
      game = decodeColony(encodeColony(game));
      game.advance(const Duration(seconds: 1));
      expect(game.queen.at.x, start.x);
      expect(game.queen.at.z, start.z);
      expect(game.queen.at.y, lessThan(before.y));
    }
    expect(game.queen.room, -1);
    expect(game.queen.at, ground(start.x, start.z));
    final soil = game.soil.length;
    game.digStep(game.queen, heading: 0, up: true);
    game.advance(const Duration(seconds: 1));
    expect(game.soil.length, soil);
    expect(game.queen.at, ground(start.x, start.z));
  });

  test('A diagonal from the surface can turn straight after one scoop', () {
    game.digStep(game.queen, heading: 0, down: true, sideways: east);
    game.advance(const Duration(seconds: 1));
    final after = game.queen.at;
    expect(after.x, greaterThan(surface.x));
    expect(after.y, greaterThan(surface.y));
    game.digStep(game.queen, heading: .6, down: true);
    game.advance(const Duration(seconds: 1));
    expect(game.queen.at.x, after.x);
    expect(game.queen.at.z, after.z);
    expect(game.queen.at.y, greaterThan(after.y));
  });

  test('Turning straight back does not open a duplicate room', () {
    startInNest(game);
    final ant = game.queen;
    final start = ant.at;
    for (var i = 0; i < 4; i++) {
      game.digStep(ant, heading: 0, down: true);
      game.advance(const Duration(seconds: 1));
    }
    for (var i = 0; i < 4; i++) {
      game.digStep(ant, heading: 0, up: true);
      game.advance(const Duration(seconds: 1));
    }
    expect(ant.at, start);
    expect(ant.roaming, isTrue);
    expect(game.slots, 1);
  });

  test('A shaft from the chamber rim stays straight in both directions', () {
    startInNest(game);
    final ant = game.queen;
    ant.at += const Spot(25, 0, 15);
    final start = ant.at;
    for (var i = 0; i < Colony.chamberGrains; i++) {
      game.digStep(ant, heading: 0, down: true);
      game.advance(const Duration(seconds: 1));
    }
    expect(ant.at, start.above(-Tunnels.levelDepth));
    game.digStep(ant, heading: 0, up: true);
    game.advance(const Duration(seconds: 2));
    expect(ant.at, start);
    expect(ant.room, 0);
  });

  test('One short scoop throws ten grains, then waits across a save', () {
    game.digStep(game.queen, heading: 0);
    game.advance(const Duration(milliseconds: 200));
    expect(game.soil, isEmpty);
    game = decodeColony(encodeColony(game));
    game.advance(const Duration(milliseconds: 800));
    expect(game.soil, hasLength(10));
    expect(game.soil.map((g) => g.end).toSet(), hasLength(10));
    expect(game.digging.first, 1);
    final stopped = game.queen.at;
    expect(stopped.distanceTo(surface), inInclusiveRange(1, 20));
    game = decodeColony(encodeColony(game));
    game.advance(const Duration(seconds: 6));
    expect(game.queen.at, stopped);
    expect(game.soil, hasLength(10));
    expect(game.slots, 0);
    game.digStep(game.queen, heading: 0);
    game.advance(const Duration(seconds: 1));
    expect(game.soil, hasLength(20));
    expect(game.digging.first, 2);
  });

  test(
    'Eight separate presses finish one branch and stop at both frame rates',
    () {
      for (final fps in [30, 120]) {
        final nest = Colony('Hill', Species.bull, 42);
        startInNest(nest);
        final ant = nest.queen;
        for (var i = 1; i <= Colony.chamberGrains; i++) {
          final before = ant.at;
          nest.digStep(ant, heading: 0);
          for (var f = 0; f < fps; f++) {
            nest.advance(
              Duration(
                microseconds: (f + 1) * 1000000 ~/ fps - f * 1000000 ~/ fps,
              ),
            );
          }
          expect(nest.soil, hasLength(i * 10));
          expect(ant.at.distanceTo(before), inInclusiveRange(30, 40));
          expect(
            nest.doorway(0, east),
            i == Colony.chamberGrains ? starterSites.length : null,
          );
        }
        final stopped = ant.at;
        nest.advance(const Duration(seconds: 12));
        expect(ant.at, stopped);
        expect(nest.soil, isEmpty);
      }
    },
  );

  test('Returning to the last scoop does not run down the whole tunnel', () {
    startInNest(game);
    final ant = game.queen;
    for (var i = 0; i < Colony.chamberGrains - 1; i++) {
      game.digStep(ant, heading: 0);
      game.advance(const Duration(seconds: 1));
    }
    game.returnHome([ant]);
    game.advance(const Duration(seconds: 3));
    final start = ant.at;
    game.digStep(ant, heading: 0);
    game.advance(const Duration(seconds: 4));
    expect(ant.at.distanceTo(start), lessThanOrEqualTo(45));
    expect(game.doorway(0, east), starterSites.length);
    expect(ant.room, 0);
    expect(game.passage(ant), starterSites.length);
  });

  test('Grab one grain, lift it, throw it, then advance the shaft', () {
    game.tunnel(game.queen);
    game.advance(const Duration(milliseconds: 200));
    expect(game.queen.job!.scoopTick, Scoop.grab);
    expect(game.soil, isEmpty);
    expect(game.excavation(0), surface);
    final copy = decodeColony(encodeColony(game));
    for (final colony in [game, copy]) {
      colony.tunnel(colony.queen);
      colony.advance(const Duration(milliseconds: 200));
      final grain = colony.soil.single;
      expect(
        grain.start,
        const Scoop(Scoop.release)
            .grain(bodyFrame(surface, colony.queen.heading, false), 1, false),
      );
      expect(
        grain.at(colony.tick + 4, floor: colony.queen.at.y).y,
        lessThan(grain.start.y),
      );
      expect(grain.at(colony.tick + 16), grain.end);
      expect(colony.digging.first, 1);
      expect(colony.slots, 0);
      colony.advance(const Duration(seconds: 2));
      expect(colony.slots, 0);
      expect(colony.queen.at.y, greaterThan(surface.y));
      colony.advance(const Duration(milliseconds: 3200));
      expect(colony.soil, hasLength(Colony.chamberGrains));
      expect(colony.queen.room, 0);
      expect(colony.canLay, isTrue);
    }
    expect(encodeColony(game), encodeColony(copy));
  });

  test('A cancelled branch stays closed and can be finished after a save', () {
    startInNest(game);
    game.tunnel(game.queen, heading: 0);
    game.advance(const Duration(seconds: 2));
    final branch = game.sites.length - 1;
    expect(game.digging[branch], 3);
    expect(game.doorway(0, east), isNull);
    game.release(game.queen);
    game.advance(const Duration(seconds: 1));
    game = decodeColony(encodeColony(game));
    game.tunnel(game.queen, heading: 0);
    expect(game.queen.job!.room, branch);
    game.advance(const Duration(seconds: 5));
    expect(game.doorway(0, east), branch);
    expect(game.queen.room, branch);
    expect(game.soil.length, Colony.chamberGrains);
  });

  test('A shaft far from home starts directly under the explorer', () {
    final start = game.queen.at = ground(2100, 40);
    game.tunnel(game.queen);
    game.advance(const Duration(seconds: 2));
    expect(game.slots, 0);
    expect(game.queen.at.x, start.x);
    game = decodeColony(encodeColony(game));
    game.advance(const Duration(seconds: 4));
    expect(game.center(game.queen.room), start.above(-150));
    expect(game.queen.room, starterSites.length);
    expect(game.canLay, isTrue);
  });

  test(
    'Loading a retired instant dig preserves the nest and stops the order',
    () {
      startInNest(game);
      game.digStep(game.queen, heading: 0, down: true);
      final old = jsonDecode(encodeColony(game)) as Json;
      final work = old['ants'][0]['work'] as Json;
      work['blasting'] = true;
      final room = work['room'] as int;
      for (final grains in [0, Colony.chamberGrains]) {
        old['grains'][room] = grains;
        final loaded = decodeColony(jsonEncode(old));
        loaded.advance(const Duration(seconds: 1));
        expect(loaded.queen.at, game.queen.at);
        expect(loaded.capacity[room], grains == 0 ? 0 : 1);
        expect(loaded.queen.roaming, isTrue);
        expect(encodeColony(loaded), isNot(contains('blasting')));
      }
    },
  );

  test('Old half-finished chambers still have half their digging left', () {
    game.dig(game.queen, 0);
    final old = jsonDecode(encodeColony(game)) as Json;
    old.remove('grains');
    old['digging'] = [30, 0, 0, 0, 0, 0, 0, 0];
    game = decodeColony(jsonEncode(old));
    expect(game.digging.first, Colony.chamberGrains ~/ 2);
    game.advance(const Duration(seconds: 4));
    expect(game.slots, 1);
  });

  test('Acid leaves the lifted abdomen, flicks forward and recovers', () {
    final ant = game.queen;
    ant.at = ground(930, 220);
    game.shoot([ant], podCenter(0));
    final frame = bodyFrame(ant.at, ant.heading, true);
    Spot tip(int age) {
      final spray = Spray(age);
      return spray.nozzle(spray.abdomen(frame, 1, true, 0), 1, true);
    }

    expect(tip(5).y, lessThan(tip(0).y));
    expect((tip(7) - tip(5)).dot(frame.x), greaterThan(10));
    expect(tip(Spray.duration), tip(0));
    game.advance(const Duration(milliseconds: 200));
    expect(game.shots.single.age, -1);
    final copy = decodeColony(encodeColony(game));
    for (final colony in [game, copy]) {
      colony.advance(const Duration(milliseconds: 34));
      expect(colony.shots.single.age, 0);
      expect(
        colony.shots.single.start.distanceTo(tip(Spray.release)),
        lessThan(.001),
      );
      expect(colony.openedPods, isEmpty);
      colony.advance(const Duration(milliseconds: 300));
      expect(colony.openedPods, {(0, 0)});
    }
    expect(encodeColony(game), encodeColony(copy));
  });
}

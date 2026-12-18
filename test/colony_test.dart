import 'package:ant_life/game/colony.dart';
import 'package:ant_life/game/encounter.dart';
import 'package:ant_life/game/nest.dart';
import 'package:ant_life/game/save.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures.dart';

void main() {
  late Colony game;
  late Ant queen;
  void wait(int seconds) => game.advance(Duration(seconds: seconds));
  void dig(int i) {
    expect(game.dig(queen, i), isTrue);
    wait(7);
  }

  setUp(() {
    game = Colony('Explorer', Species.weaver, 12);
    queen = game.ants.first;
  });

  test('Recharge at 25s and hatch at 60s survive a save down to the tick', () {
    game.autoLay = false;
    expect(game.lay(), isFalse);
    expect(game.dig(queen, 2), isFalse);
    dig(0);
    expect(game.lay(), isTrue);
    expect(game.lay(), isFalse);
    wait(12);
    game = decodeColony(encodeColony(game));
    expect(game.seconds(game.queen.eggReadyAt), 13);
    expect(game.seconds(game.eggs.first.due), 48);
    game.advance(const Duration(milliseconds: 12999));
    expect(game.lay(), isFalse);
    expect(game.laid, 1);
    expect(game.food, 2);
    expect(game.water, 2);
    game.advance(const Duration(milliseconds: 1));
    expect(game.lay(), isTrue);
    game.advance(const Duration(milliseconds: 34999));
    expect(game.workers, 0);
    game.advance(const Duration(milliseconds: 1));
    expect(game.workers, 1);
    expect(game.eggs.single.id, 2);
    wait(24);
    expect(game.workers, 1);
    wait(1);
    expect(game.workers, 2);
  });

  test(
    'Queens recharge independently and five eggs fit with only three meals',
    () {
      game.autoLay = false;
      dig(0);
      for (var i = 1; i < 5; i++) {
        game.ants.add(Ant(-10 * i, 0, royal: true, network: game.sites));
      }
      for (final mother in game.queens) {
        expect(game.lay(mother), isTrue);
        expect(game.lay(mother), isFalse);
      }
      expect(game.food, 0);
      expect(game.water, 0);
      wait(59);
      expect(game.eggs, hasLength(5));
      wait(1);
      expect(game.workers, 4);
      expect(game.army, 1);
    },
  );

  test('Eggs fill open spaces before stacking at the entrance', () {
    game.autoLay = false;
    dig(0);
    dig(1);
    for (var i = 0; i < 3; i++) {
      if (i > 0) wait(25);
      expect(game.lay(), isTrue);
    }
    expect(game.eggs.map((egg) => egg.room), [0, 1, 0]);
  });

  test('Widening keeps adding room even with eggs inside', () {
    dig(0);
    dig(0);
    expect(game.slots, 2);
    dig(0);
    expect(game.slots, 3);
    game.lay();
    dig(0);
    expect(game.slots, 4);
  });

  test('Workers use tunnels to move eggs and reserve the destination', () {
    game.autoLay = false;
    dig(0);
    // Keep the carrier in the nest instead of sending her out for supplies.
    game.food = game.water = 5;
    game.lay();
    wait(60);
    final worker = game.ants.last;
    expect(game.dig(worker, 1), isTrue);
    wait(6);
    expect(game.lay(), isTrue);
    expect(game.carry(worker, 1), isTrue);
    expect(game.hasRoom, isFalse);
    wait(4);
    expect(game.eggs.single.room, 1);
    expect(worker.job?.duty, isNot(Duty.carry));
    expect(route(4, 5), [4, 1, 0, 2, 5]);
  });

  test('30 and 120 frames advance the same moving ant in one second', () {
    dig(0);
    game.dig(queen, 2);
    final fast = decodeColony(encodeColony(game));
    void run(Colony c, int fps) {
      for (var i = 0; i < fps; i++) {
        c.advance(
          Duration(microseconds: (i + 1) * 1000000 ~/ fps - i * 1000000 ~/ fps),
        );
      }
    }

    run(game, 30);
    run(fast, 120);
    expect(queen.at.x, greaterThan(surface.x));
    expect(fast.ants.first.at, queen.at);
    expect(encodeColony(fast), encodeColony(game));
    for (final colony in [game, fast]) {
      colony.move([colony.queen], ground(3000), explore: true);
    }
    for (var i = 0; i < 8; i++) {
      run(game, 30);
      run(fast, 120);
    }
    expect(game.queen.at.x, greaterThan(1200));
    expect(encodeColony(fast), encodeColony(game));
  });

  test('Combat, shots, time and digging survive a save and restore', () {
    dig(0);
    wait(14);
    game.bug = Visitor(Insect.scout, true)..age = 240;
    game.dig(queen, 1);
    wait(1);
    game.shoot([queen], game.bug!.at);
    final copy = decodeColony(encodeColony(game));
    copy.advance(const Duration(seconds: 4));
    wait(4);
    expect(game.bug!.hp, game.bug!.maximum - 4);
    expect(encodeColony(copy), encodeColony(game));
    game.attack([queen]);
    wait(8);
    expect(game.victories, 1);
    expect(game.attacking, isFalse);
  });

  test(
    'A cockroach needs ten ants for melee but takes acid damage at range',
    () {
      dig(0);
      game.nextVisitor = 5000;
      game.bug = Visitor(Insect.roach, true)..age = 210;
      for (var i = 1; i <= 9; i++) {
        game.ants.add(Ant(i, 0));
      }
      game.attack(game.ants.take(9));
      wait(5);
      expect(game.bug!.hp, game.bug!.maximum);
      game.shoot([game.ants.last], game.bug!.at);
      wait(1);
      expect(game.bug!.hp, game.bug!.maximum - 1);
      expect(game.ants.last.fighting, isFalse);
      final before = game.food;
      game.attack([game.ants.last]);
      wait(8);
      expect(game.victories, 1);
      expect(game.food, greaterThan(before));
    },
  );

  test('Acid bursts a pod only once, even with a volley and a reload', () {
    game.ants.add(Ant(1, -1));
    game.shoot(game.ants, podCenter(-2));
    game.shoot(game.ants, podCenter(0));
    expect(game.shots, hasLength(2));
    game.advance(const Duration(milliseconds: 550));
    expect(game.openedPods, {(-2, 0)});
    expect(game.food, 5);
    game = decodeColony(encodeColony(game));
    wait(1);
    game.shoot(game.ants, podCenter(-2));
    wait(1);
    expect(game.food, 5);
    expect(game.shots, isEmpty);
  });

  test(
    'Explorers cross hills in either direction and walk back to the entrance',
    () {
      dig(0);
      game.nextVisitor = 99999;
      // Isolate the walking route from guard damage on this long trip.
      for (final nest in game.rivals) {
        nest.biteReady = 99999;
      }
      for (final x in [3200.0, -2600.0]) {
        expect(game.move([queen], ground(x), explore: true), isTrue);
        wait(2);
        expect(queen.at.y, ground(queen.at.x).y);
        expect(queen.at.y, isNot(surface.y));
        game = decodeColony(encodeColony(game));
        queen = game.queen;
        wait(42);
        expect(queen.at, ground(x));
      }
      game.release(queen);
      wait(2);
      expect(queen.at, ground(queen.at.x));
      wait(22);
      expect(queen.room, 0);
    },
  );

  test('Visitors and shots follow the expedition across a save', () {
    game.move([queen], ground(2100, 800), explore: true);
    wait(15);
    expect(game.bug!.origin, 2100);
    game = decodeColony(encodeColony(game));
    expect(game.bug!.origin, 2100);
    expect(game.bug!.z, 800);
    final enemy = game.bug!;
    game.shoot([game.queen], ground(enemy.at.x, 0));
    wait(1);
    expect(enemy.hp, enemy.maximum);
    game.shoot([game.queen], enemy.at);
    wait(1);
    expect(enemy.hp, enemy.maximum - 1);
  });

  test('Turning the joystick while climbing still gets the ant outside', () {
    dig(0);
    for (var i = 0; i < 50; i++) {
      game.move([queen], ground(600.0 + i, 600), explore: true);
      game.advance(const Duration(milliseconds: 40));
    }
    expect(queen.room, -1);
    expect(queen.at.z, greaterThan(50));
  });

  test('Diagonal steering, saving, stopping and returning along Z', () {
    dig(0);
    game.nextVisitor = 99999;
    // Walk south to stay clear of Clover's patrol.
    game.move([queen], ground(900, -400), explore: true);
    wait(2);
    game = decodeColony(encodeColony(game));
    queen = game.queen;
    expect(queen.job!.target, ground(900, -400));
    wait(3);
    expect(queen.at, ground(900, -400));
    game.move([queen], ground(600, -400), explore: true);
    wait(1);
    expect(queen.at, ground(750, -400));
    final stop = queen.at;
    game.move([queen], stop, explore: true);
    wait(1);
    expect(queen.at, stop);
    expect(game.lay(), isTrue);
    wait(1);
    expect(queen.at.z, lessThan(0));
    expect(queen.at, ground(queen.at.x, queen.at.z));
    wait(4);
    expect(queen.room, 0);
  });

  test('Empty reserves allow laying while workers gather supplies', () {
    game.autoLay = false;
    dig(0);
    game.food = game.water = 0;
    expect(game.lay(), isTrue);
    expect(game.food, 0);
    expect(game.water, 0);
    wait(80);
    expect(game.fed, isTrue);
    final meals = game.food;
    expect(game.lay(), isTrue);
    expect(game.food, meals - 1);
  });

  test('Workers choose a dig site and move an egg to safety once', () {
    game.autoLay = false;
    dig(0);
    game.nextVisitor = 99999;
    game.lay();
    wait(105);
    expect(game.capacity[1], 1);
    expect(game.lay(), isTrue);
    game.advance(const Duration(milliseconds: 4700));
    expect(game.eggs.single.room, isNot(0));
    expect(game.eggs.single.moved, isTrue);
  });

  test('Group move, then automatic work and shared excavation', () {
    dig(0);
    final worker = Ant(1, 0);
    game.ants.add(worker);
    for (final ant in game.ants) {
      game.dig(ant, 2);
    }
    game.advance(const Duration(milliseconds: 4100));
    expect(game.capacity[2], 1);
    expect(game.move(game.ants, const Spot(810, 210)), isTrue);
    wait(5);
    expect(queen.at.x, closeTo(810, 10));
    expect(worker.at.distanceTo(queen.at), closeTo(46, 8));
    wait(6);
    expect(worker.job?.manual, isNot(true));
    expect(queen.job, isNull);
  });

  test('Aggressive visitors stun nearby ants, peaceful ones pass by', () {
    game.nextVisitor = 9999;
    for (final kind in [Insect.scout, Insect.raider]) {
      game.bug = Visitor(kind, true)..age = 210;
      wait(3);
      expect(game.stunned(queen), kind.hostile);
    }
  });

  test('Map features repeat after leaving and returning to a location', () {
    List<Landmark> row(int seed) => [
      for (var x = -50; x <= 50; x++) landmark(seed, x, 17),
    ];
    final first = row(game.seed);
    expect(row(game.seed + 1), isNot(first));
    expect(row(decodeColony(encodeColony(game)).seed), first);
  });

  test('Separate jobs survive saving while a worker is carrying supplies', () {
    game.autoLay = false;
    dig(0);
    game.ants.addAll([Ant(1, 0), Ant(2, 0)]);
    game.laid = 2;
    game.gather(game.ants[1], Duty.food);
    game.gather(game.ants[2], Duty.water);
    wait(5);
    expect(game.ants[1].job!.loaded, isTrue);
    expect(game.ants[2].job!.loaded, isTrue);
    final copy = decodeColony(encodeColony(game));
    wait(6);
    copy.advance(const Duration(seconds: 6));
    expect(game.food, 5);
    expect(game.water, 5);
    expect(encodeColony(copy), encodeColony(game));
  });

  test('An old save keeps the nest and the original hatch deadline', () {
    final restored = decodeColony('''
      {"name":"Explorer","weaver":"jade","seed":42,"tick":600,"laid":2,
       "ready":900,"venom":0,"wins":1,"next":1200,"visits":1,
       "capacity":[1,1,0,0,0,0,0,0],"eggs":[[2,1,1180]],
       "ants":[{"id":0,"room":0,"x":600,"y":341,"right":true,"path":[]},
               {"id":1,"room":1,"x":352,"y":374,"right":true,"path":[]}]}
    ''');
    expect(restored.species, Species.weaver);
    expect(restored.slots, 2);
    expect(restored.workers, 1);
    expect(restored.canLay, isTrue);
    restored.advance(const Duration(seconds: 19));
    expect(restored.workers, 1);
    restored.advance(const Duration(seconds: 1));
    expect(restored.workers, 2);
  });

  test('Queens hatch 5 to 10 apart past 25, even across a save', () {
    game.autoLay = false;
    dig(0);
    // Advance a large clutch to exercise the royal sequence without waiting
    // for a whole colony to perform hundreds of unrelated errands.
    for (var i = 0; i < 65; i++) {
      game.eggs.add(Egg(++game.laid, 0, game.tick + Colony.hatchDelay));
    }
    wait(60);
    expect(game.army, 13);
    expect(game.complete, isTrue);
    expect(game.hatched, 65);
    game = decodeColony(encodeColony(game));
    final mother = game.queens.last;
    expect(mother.id, greaterThan(55));
    expect(game.lay(mother), isTrue);
    for (var i = 1; i < 10; i++) {
      game.eggs.add(Egg(++game.laid, 0, game.tick + Colony.hatchDelay));
    }
    wait(60);
    var previous = 0;
    for (final q in game.queens.skip(1)) {
      expect(q.id - previous, inInclusiveRange(5, 10));
      previous = q.id;
    }
    expect(previous, greaterThan(65));
    expect(game.hatched, 75);
    expect(game.lay(game.ants[1]), isFalse);
  });

  test('Tunnels branch beyond the starter rooms and ants can walk home', () {
    game.nextInvasion = 100000;
    game.tunnel(queen);
    expect(queen.room, -1);
    wait(6);
    expect(queen.room, 0);
    for (var i = 0; i < 20; i++) {
      game.tunnel(queen, heading: i < 10 ? 0 : 1.57);
      wait(7);
    }
    expect(queen.at.x, greaterThan(2500));
    expect(queen.at.z, greaterThan(2200));
    expect(game.slots, 21);
    game = decodeColony(encodeColony(game));
    expect(game.sites.length, starterSites.length + 20);
    expect(game.queen.at, queen.at);
    game.queen.go(0);
    expect(game.queen.path.length, 21);
    // Twenty 285-unit sections take about 38 seconds at 150 units per second.
    wait(40);
    expect(game.queen.room, 0);
    expect(
      Colony('Fresh', Species.house, 42).sites.length,
      starterSites.length,
    );
  });

  test(
    'Manual walking stops at the edge, reverses, and works at 30 or 120 fps',
    () {
      startInNest(game);
      final end = game.addRoom(game.center(0) + const Spot(-285, 35), 0);
      final fast = decodeColony(encodeColony(game));
      void walk(Colony c, int fps, double x) {
        for (var i = 0; i < fps; i++) {
          c.advance(
            Duration(
              microseconds: (i + 1) * 1000000 ~/ fps - i * 1000000 ~/ fps,
            ),
            walkers: {c.queen},
            direction: Spot(x, 0),
          );
        }
      }

      walk(game, 30, -1);
      walk(fast, 120, -1);
      expect(encodeColony(fast), encodeColony(game));
      final halfway = queen.at;
      expect(halfway.x, lessThan(500));
      wait(2);
      expect(queen.at, halfway);
      game = decodeColony(encodeColony(game));
      walk(game, 30, 1);
      expect(game.queen.room, 0);
      for (var i = 0; i < 4; i++) {
        walk(game, 30, -1);
      }
      expect(game.queen.room, end);
      expect(game.queen.at.x, game.center(end).x - 64);
      expect(game.lay(), isTrue);
    },
  );

  test(
    'A wall blocks walking and orders, saves and reopens from either side',
    () {
      startInNest(game);
      final edge = game.addRoom(game.center(0) + const Spot(-285, 0), 0);
      final helper = Ant(1, edge, network: game.sites);
      game.ants.add(helper);
      helper.go(0);
      game.tunnel(queen, heading: 3.14159);
      expect(game.walls, {edge});
      game.advance(
        const Duration(seconds: 4),
        walkers: {queen},
        direction: const Spot(-1, 0),
      );
      expect(helper.room, edge);
      expect(queen.room, 0);
      expect(queen.at.x, game.center(0).x - 64);
      game = decodeColony(encodeColony(game));
      expect(game.walls, {edge});
      game.tunnel(game.ants.last, heading: 0);
      wait(2);
      expect(game.walls, {edge});
      wait(2);
      expect(game.walls, isEmpty);
      game.advance(
        const Duration(seconds: 2),
        walkers: {game.queen},
        direction: const Spot(-1, 0),
      );
      expect(game.queen.room, edge);
      expect(game.ants.last.room, 0);
    },
  );

  test('New allies join immediately and finish digging across a save', () {
    final nest = game.rivals.first;
    for (var i = 0; i < 4; i++) {
      game.shoot([queen], nest.at);
      wait(1);
    }
    // The last two points come from the next acid pulses.
    wait(1);
    expect(game.workers, nest.guards + 1);
    expect(game.army, 0);
    expect(game.recruitedQueen(nest).caste, Caste.queen);
    expect(game.walls, {nest.room});
    wait(10);
    game = decodeColony(encodeColony(game));
    expect(game.walls, {nest.room});
    wait(2);
    expect(game.walls, isEmpty);
    expect(game.rivals.first.diggingUntil, isNull);
    expect(game.workers, nest.guards + 1);
    wait(46);
    // The captured nursery's first four eggs have hatched.
    expect(game.workers, nest.guards + 1 + 4);
  });

  test('A mid-raid save can win, join both nests and recruit a queen', () {
    game.autoLay = false;
    game.nextVisitor = 99999;
    game.raid([queen], game.rivals.first);
    wait(5);
    expect(game.rivals.first.hp, lessThan(game.rivals.first.strength));
    game = decodeColony(encodeColony(game));
    wait(28);
    final nest = game.rivals.first;
    expect(nest.captured, isTrue);
    expect(game.queens.length, 2);
    expect(game.ants.length, 3 + nest.guards);
    expect(game.hatched, 0);
    final recruit = game.queens.last;
    expect(game.sites[recruit.room].parent, nest.room);
    expect(game.lay(recruit), isTrue);
    expect(game.eggs.single.room, recruit.room);
    final copy = decodeColony(encodeColony(game));
    expect(encodeColony(copy), encodeColony(game));
    final q = copy.queens.last;
    q.go(0);
    expect(q.path, [recruit.room, nest.room, 0]);
    copy.advance(const Duration(seconds: 10));
    expect(q.room, 0);
    expect(copy.hatched, 0);
    copy.advance(const Duration(seconds: 50));
    expect(copy.hatched, 1);
  });

  test('Acid can win the original nests once, even with extra hits', () {
    game.nextVisitor = 99999;
    for (final rival in game.rivals.take(3)) {
      final before = game.queens.length;
      for (var i = 0; i < rival.strength ~/ 3 + 1; i++) {
        game.shoot([queen], rival.at);
        wait(1);
      }
      expect(rival.captured, isTrue);
      expect(game.queens.length, before + 1);
      expect(route(rival.room!, 0, game.sites).last, 0);
    }
    expect(game.queens.length, 4);
    expect(game.ants.map((a) => a.id).toSet().length, game.ants.length);
  });

  test('Every round brings all seven animals', () {
    final visitors = {
      for (var i = 1; i <= 7; i++) Visitor.spawn(game.seed, i, surface).kind,
    };
    expect(visitors, Insect.values.toSet());
  });
}

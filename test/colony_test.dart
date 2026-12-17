import 'package:ant_life/game/colony.dart';
import 'package:ant_life/game/encounter.dart';
import 'package:ant_life/game/nest.dart';
import 'package:ant_life/game/save.dart';
import 'package:flutter_test/flutter_test.dart';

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

  test('Eggs require space. Hatching frees the slot after 20 seconds', () {
    expect(game.lay(), isFalse);
    expect(game.dig(queen, 2), isFalse);
    dig(0);
    expect(game.lay(), isTrue);
    wait(19);
    expect(game.lay(), isFalse);
    expect(game.workers, 0);
    wait(1);
    expect(game.workers, 1);
    expect(game.lay(), isTrue);
  });

  test('Ten second cooldown and every fifth hatchling is a soldier', () {
    dig(0);
    dig(1);
    game.food = game.water = 5;
    for (var i = 0; i < 5; i++) {
      expect(game.lay(), isTrue);
      wait(9);
      expect(game.lay(), isFalse);
      wait(1);
    }
    wait(10);
    expect(game.workers, 4);
    expect(game.army, 1);
  });

  test('Overdigging causes a cave-in and occupied rooms are protected', () {
    dig(0);
    dig(0);
    expect(game.slots, 2);
    dig(0);
    expect(game.slots, 1);
    dig(0);
    game.lay();
    expect(game.dig(queen, 0), isFalse);
  });

  test('Workers use tunnels to move eggs and reserve the destination', () {
    dig(0);
    game.lay();
    wait(20);
    final worker = game.ants.last;
    expect(game.dig(worker, 1), isTrue);
    wait(6);
    expect(game.lay(), isTrue);
    expect(game.carry(worker, 1), isTrue);
    expect(game.hasRoom, isFalse);
    wait(6);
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
  });

  test('Combat, shots, time and digging survive a save and restore', () {
    dig(0);
    wait(14);
    game.bug = Visitor(Insect.beetle, true)..age = 240;
    game.dig(queen, 1);
    wait(1);
    game.shoot([queen], game.bug!.at);
    final copy = decodeColony(encodeColony(game));
    copy.advance(const Duration(seconds: 4));
    wait(4);
    expect(game.bug!.hp, game.bug!.maximum - 3);
    expect(encodeColony(copy), encodeColony(game));
    game.attack([queen]);
    wait(8);
    expect(game.victories, 1);
    expect(game.attacking, isFalse);
  });

  test('A cockroach needs ten ants in reach, even with toxic shots', () {
    dig(0);
    game.nextVisitor = 5000;
    game.bug = Visitor(Insect.roach, true)..age = 210;
    for (var i = 1; i <= 9; i++) {
      game.ants.add(Ant(i, 0));
    }
    game.attack(game.ants.take(9));
    wait(5);
    game.shoot(game.ants.take(9), game.bug!.at);
    wait(1);
    expect(game.bug!.hp, game.bug!.maximum);
    expect(game.ants.last.fighting, isFalse);
    final before = game.food;
    game.attack([game.ants.last]);
    wait(8);
    expect(game.victories, 1);
    expect(game.food, greaterThan(before));
  });

  test('Empty reserves block laying until a forager delivers both', () {
    dig(0);
    game.food = game.water = 0;
    expect(game.lay(), isFalse);
    game.ants.add(Ant(1, 0));
    wait(18);
    expect(game.fed, isTrue);
    final meals = game.food;
    expect(game.lay(), isTrue);
    expect(game.food, meals - 1);
  });

  test('Workers choose a dig site and move an egg to safety once', () {
    dig(0);
    game.nextVisitor = 99999;
    game.lay();
    wait(50);
    expect(game.capacity[1], 1);
    expect(game.lay(), isTrue);
    wait(8);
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
    game.advance(const Duration(milliseconds: 1300));
    expect(game.capacity[2], 1);
    expect(game.move(game.ants, const Spot(810, 210)), isTrue);
    wait(5);
    for (final ant in game.ants) {
      expect(ant.at.x, closeTo(810, 10));
    }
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

  test('An old colour save keeps the nest, ants and hatch timers', () {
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
    restored.advance(const Duration(seconds: 20));
    expect(restored.workers, 2);
  });

  test('A full colony keeps playing after the goal', () {
    dig(0);
    for (var i = 0; i < Colony.goal; i++) {
      expect(game.lay(), isTrue);
      wait(20);
    }
    expect(game.army, 5);
    expect(game.workers, 20);
    expect(game.lay(), isFalse);
    expect(game.ants.length, 26);
    expect(game.complete, isTrue);
  });
}

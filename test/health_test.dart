import 'package:ant_life/game/colony.dart';
import 'package:ant_life/game/encounter.dart';
import 'package:ant_life/game/nest.dart';
import 'package:ant_life/game/save.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures.dart';

void main() {
  late Colony game;
  setUp(() => game = Colony('Grove', Species.weaver, 12)..nextVisitor = 99999);
  void wait(int ms) => game.advance(Duration(milliseconds: ms));

  test('Workers, soldiers and queens start with their own lives', () {
    game.ants.addAll([Ant(1, -1), Ant(5, -1), Ant(7, -1, royal: true)]);
    expect(game.ants.map((ant) => ant.hp), [30, 10, 20, 30]);
    game.ants[1].takeDamage(4);
    final copy = decodeColony(encodeColony(game));
    expect(copy.ants.map((ant) => ant.hp), [30, 6, 20, 30]);
    expect(copy.ants[1].maximum, 10);
  });

  test('A bite costs four lives for each attacker in range', () {
    final visitor = game.bug = Visitor(Insect.scout, true)..age = 240;
    game.ants.add(Ant(5, -1));
    game.attack(game.ants);
    wait(1000);
    expect(visitor.hp, 2);
    wait(1000);
    expect(visitor.hp, 0);
    expect(game.victories, 1);
  });

  test('Acid hits on contact then once per second, including after a save', () {
    final visitor = game.bug = Visitor(Insect.roach, true)..age = 240;
    game.shoot(game.ants, visitor.at);
    wait(533);
    expect(visitor.hp, 42);
    wait(1);
    expect(visitor.hp, 41);
    for (var pulse = 1; pulse <= 5; pulse++) {
      wait(999);
      expect(game.bug!.hp, 42 - pulse);
      wait(1);
      expect(game.bug!.hp, 41 - pulse);
      if (pulse == 2) game = decodeColony(encodeColony(game));
    }
    wait(2000);
    expect(game.bug!.hp, 36);
    expect(game.bug!.acidHits, isEmpty);
  });

  test('Two drops stack on a flag and capture it only once', () {
    final nest = game.rivals.first;
    game.shoot([game.queen, Ant(1, -1)], nest.at);
    wait(550);
    expect(nest.hp, 10);
    game = decodeColony(encodeColony(game));
    wait(4000);
    expect(game.rivals.first.hp, 2);
    wait(1000);
    expect(game.rivals.first.hp, 0);
    expect(game.rivals.first.acidHits, isEmpty);
    expect(game.queens, hasLength(2));
  });

  test('Defeated ants stop fighting and recover at home after ten seconds', () {
    startInNest(game);
    final ant = game.queen..hp = 3;
    final wave = game.invasion = Invasion(0, 0, 0);
    wave.squad.add(
      Invader(1, game.sites)
        ..room = 0
        ..at = ant.at,
    );
    wait(1000);
    expect(wave.squad.single.hp, 16);
    expect(ant.hp, 0);
    expect(game.canLay, isFalse);
    game.shoot([ant], ant.at);
    expect(game.shots, isEmpty);
    game.invasion = null;
    game = decodeColony(encodeColony(game));
    wait(9999);
    expect(game.queen.hp, 0);
    wait(1);
    expect(game.queen.hp, 30);
    expect(game.queen.room, 0);
    expect(game.canLay, isTrue);
  });

  test('Acid follows a moving guard and stops after the fifth pulse', () {
    final guard = game.rivals.first.defenders.first;
    game.shoot([game.queen], guard.at);
    wait(550);
    expect(guard.hp, 9);
    final start = guard.at;
    game = decodeColony(encodeColony(game));
    wait(6500);
    final moved = game.rivals.first.defenders.first;
    expect(moved.at, isNot(start));
    expect(moved.hp, 4);
    expect(moved.acidHits, isEmpty);
  });

  test('Acid on one visitor never passes to a replacement', () {
    final first = game.bug = Visitor(Insect.beetle, true)..age = 240;
    game.shoot(game.ants, first.at);
    wait(3600);
    expect(game.bug, isNull);
    game.bug = Visitor(Insect.beetle, true);
    wait(3000);
    expect(game.bug!.hp, 4);
    expect(game.victories, 1);
  });
}

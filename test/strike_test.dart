import 'package:ant_life/game/colony.dart';
import 'package:ant_life/game/nest.dart';
import 'package:ant_life/game/save.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures.dart';

void main() {
  test('The same guard is chased after saving at 30 and 120 fps', () {
    final game = Colony('Hunt', Species.weaver, 17);
    final nest = game.rivals.first;
    final guard = nest.defenders.last;
    game.strike([game.queen], guard.at, foe: guard);
    game.advance(const Duration(milliseconds: 200));
    final fast = decodeColony(encodeColony(game));
    for (final (c, fps) in [(game, 30), (fast, 120)]) {
      for (var i = 0; i < fps * 4; i++) {
        c.advance(
          Duration(microseconds: (i + 1) * 1000000 ~/ fps - i * 1000000 ~/ fps),
        );
      }
      expect(c.rivals.first.defenders.last.stunnedUntil, greaterThan(0));
      expect(c.rivals.first.defenders.first.stunnedUntil, 0);
      expect(c.rivals.first.hp, nest.strength);
    }
    expect(encodeColony(fast), encodeColony(game));
  });

  test('Only the targeted invader is bitten and walls block the chase', () {
    final game = Colony('Defence', Species.weaver, 42)..nextVisitor = 100000;
    startInNest(game);
    final room = game.addRoom(game.center(0) + const Spot(280, 0), 0);
    game.walls.add(room);
    final wave = Invasion(0, room, 0);
    game.invasion = wave;
    for (var i = 1; i <= 2; i++) {
      wave.squad.add(
        Invader(i, game.sites)
          ..room = room
          ..at = game.center(room),
      );
    }
    final foe = wave.squad.last;
    game.strike([game.queen], foe.at, foe: foe);
    game.advance(const Duration(seconds: 3));
    expect(game.queen.room, 0);
    expect(wave.squad, hasLength(2));
    game.walls.clear();
    game.advance(const Duration(milliseconds: 1950));
    expect(game.queen.room, room);
    expect(wave.squad.first.hp, 20);
    expect(foe.hp, 16);
  });

  test('Biting a pod gives food once, friendly ants are unharmed', () {
    final game = Colony('Pods', Species.bull, 27);
    final friend = Ant(1, -1, network: game.sites)
      ..at = ground(firstPodX)
      ..job = Job(Duty.explore, -1, target: ground(firstPodX));
    game.ants.add(friend);
    game.strike(game.ants, podCenter(0));
    game.advance(const Duration(seconds: 2));
    expect(game.food, 5);
    expect(friend.stunnedUntil, 0);
    expect(game.openedPods, {(0, 0)});
  });
}

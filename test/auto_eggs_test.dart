import 'package:ant_life/game/colony.dart';
import 'package:ant_life/game/nest.dart';
import 'package:ant_life/game/save.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures.dart';

void main() {
  late Colony game;
  void wait(int ms) => game.advance(Duration(milliseconds: ms));

  setUp(() {
    game = Colony('Meadow', Species.weaver, 12)
      ..nextInvasion = 100000
      ..nextVisitor = 100000;
  });

  test('First dig, idle time, recharge and hatching survive saves', () {
    wait(6000);
    expect(game.laid, 0);
    game.dig(game.queen, 0);
    wait(5600);
    expect(game.queen.room, 0);
    wait(3000);
    game = decodeColony(encodeColony(game));
    wait(1999);
    expect(game.laid, 0);
    wait(1);
    expect(game.eggs.single.room, 0);
    expect(game.seconds(game.eggs.single.due), 60);
    expect(game.lay(), isFalse);
    wait(12000);
    game = decodeColony(encodeColony(game));
    wait(12999);
    expect(game.laid, 1);
    wait(1);
    expect(game.laid, 2);
    expect(game.food, 1);
    expect(game.water, 1);
    expect(game.lay(), isFalse);
    wait(34999);
    expect(game.hatched, 0);
    wait(1);
    expect(game.hatched, 1);
    expect(game.eggs.map((e) => e.id), [2, 3]);
  });

  test('Idle and manual eggs share one timer per queen, even with no food', () {
    startInNest(game);
    game.food = game.water = 0;
    final second = Ant(-10, 0, royal: true, network: game.sites);
    game.ants.add(second);
    wait(4000);
    expect(game.lay(), isTrue);
    wait(1000);
    expect(game.laid, 2);
    expect(game.seconds(game.queen.eggReadyAt), 24);
    expect(game.seconds(second.eggReadyAt), 25);
    wait(23999);
    expect(game.laid, 2);
    wait(1);
    expect(game.laid, 3);
    expect(game.lay(), isFalse);
    wait(1000);
    expect(game.laid, 4);
    expect(game.food, 0);
    expect(game.water, 0);
  });

  test(
    'Steering restarts the wait, then the queen stays where you left her',
    () {
      startInNest(game);
      wait(4900);
      game.advance(
        const Duration(seconds: 7),
        walkers: {game.queen},
        direction: const Spot(1, 0),
      );
      final stop = game.queen.at;
      wait(4999);
      expect(game.laid, 0);
      wait(1);
      expect(game.laid, 1);
      expect(game.queen.at, stop);
      expect(game.queen.roaming, isTrue);
    },
  );

  test('No automatic eggs in passages, on orders or while stunned', () {
    startInNest(game);
    final queen = game.queen;
    game.capacity[1] = 1;
    queen.job = Job(Duty.roam, 1);
    wait(6000);
    queen.job = Job(Duty.defend, 0, target: game.center(0));
    wait(6000);
    expect(queen.job!.duty, Duty.defend);
    game.release(queen);
    queen.stunnedUntil = game.tick + 6 * Colony.hz;
    wait(6000);
    expect(game.laid, 0);
    wait(5000);
    expect(game.laid, 1);
  });

  test('The saved switch preserves manual play and the same cooldown', () {
    startInNest(game);
    game.autoLay = false;
    game = decodeColony(encodeColony(game));
    wait(30000);
    expect(game.laid, 0);
    expect(game.lay(), isTrue);
    game.autoLay = true;
    wait(24999);
    expect(game.laid, 1);
    wait(1);
    expect(game.laid, 2);
  });
}

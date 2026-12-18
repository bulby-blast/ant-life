import 'package:ant_life/game/colony.dart';
import 'package:ant_life/game/nest.dart';
import 'package:ant_life/game/save.dart';
import 'package:ant_life/game/visit.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Visit every rival without a raid, even before the first hatch', () {
    final game = Colony('Scout', Species.house, 27);
    for (final rival in game.rivals) {
      final visit = game.visit = NestVisit(rival);
      game.advance(const Duration(seconds: 3));
      expect(visit.scout.at, NestVisit.arrival);
      expect(visit.guided, isFalse);
      expect(visit.inNursery, isTrue);
      expect(rival.captured, isFalse);
      expect(rival.hp, rival.strength);
      expect(game.queen.at, surface);
      expect(game.ants, hasLength(1));
    }
  });

  test('A detour around the eggs still allows finding the queen', () {
    final game = Colony('Grove', Species.weaver, 37);
    final visit = game.visit = NestVisit(game.rivals.first);
    for (final start in [
      const Spot(0, 70, 345),
      const Spot(-104, 70, 210),
      const Spot(-48, 0, -30),
      const Spot(118, 70, 271),
    ]) {
      visit.scout.at = start;
      visit.goToQueen();
      for (var i = 0; i < 200; i++) {
        game.advance(const Duration(milliseconds: 34));
        final p = visit.scout.at;
        expect(p.x.abs(), lessThan(NestVisit.width(p.z)));
        expect(p.y, NestVisit.floor(p.z));
        expect(p.x.abs() >= 94 || p.z <= 193 || p.z >= 311, isTrue);
      }
      expect(visit.scout.at, NestVisit.arrival);
      expect(visit.guided, isFalse);
    }
  });

  test('Steering a scout at 30 and 120 fps leaves other orders alone', () {
    Spot run(int fps) {
      final game = Colony('Garden', Species.weaver, 42);
      game.dig(game.queen, 0);
      final visit = game.visit = NestVisit(game.rivals.last);
      for (var i = 0; i < fps; i++) {
        game.advance(
          Duration(microseconds: (i + 1) * 1000000 ~/ fps - i * 1000000 ~/ fps),
          direction: const Spot(1, 0, 1),
        );
      }
      expect(game.queen.job!.duty, Duty.dig);
      expect(game.digging.first, 1);
      expect(visit.guided, isFalse);
      expect(visit.scout.at.x, greaterThan(0));
      return visit.scout.at;
    }

    expect(run(30), run(120));
  });

  test('Raiders enter the captured hill while its home link is closed', () {
    var game = Colony('Raider', Species.bull, 16);
    final nest = game.rivals.first;
    game.raid([game.queen], nest);
    for (var i = 0; i < 150 && !nest.captured; i++) {
      game.advance(const Duration(milliseconds: 100));
    }
    expect(nest.captured, isTrue);
    expect(game.queen.job?.duty, Duty.enter);
    game = decodeColony(encodeColony(game));
    game.advance(const Duration(seconds: 3));
    expect(game.walls, contains(nest.room));
    expect(game.queen.room, nest.room);
    expect(game.queen.at, game.center(nest.room!));
  });
}

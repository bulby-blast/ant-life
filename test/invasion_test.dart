import 'dart:convert';

import 'package:ant_life/game/colony.dart';
import 'package:ant_life/game/nest.dart';
import 'package:ant_life/game/save.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures.dart';

void main() {
  late Colony game;
  late Rival nest;
  void wait(int seconds) => game.advance(Duration(seconds: seconds));

  setUp(() {
    game = Colony('Meadow', Species.weaver, 16)..nextVisitor = 100000;
    nest = game.rivals.first;
  });

  test('All 18 nurseries grow independently before attacking', () {
    expect(game.rivals, hasLength(18));
    expect(game.rivals.map((r) => r.tunnels.first.at).toSet(), hasLength(18));
    wait(3);
    for (final r in game.rivals) {
      expect(r.eggs, 4);
      expect(r.eggDeadlines.first, r.layAt + 35 * Colony.hz);
      expect(r.reserve, 0);
    }
    wait(25);
    expect(game.rivals.every((r) => r.reserve == 0 && r.eggs == 8), isTrue);
    wait(32);
    expect(game.rivals.every((r) => r.reserve == 0 && r.eggs == 12), isTrue);
    wait(3);
    expect(game.rivals.every((r) => r.reserve == 4 && r.eggs == 8), isTrue);
    wait(75);
    expect(game.invasion, isNull);
    expect(
      game.rivals.every((r) => r.reserve == 16 && r.tunnels.length == 11),
      isTrue,
    );
    startInNest(game);
    wait(2);
    expect(game.invasion!.squad, hasLength(3));
    expect(nest.reserve, 13);
    expect(nest.eggs, 3);
    expect(game.rivals[1].reserve, 16);
  });

  test(
    'A raid resumes after saving, bites a lone queen and rotates attackers',
    () {
      startInNest(game);
      game.rivals.first.reserve = 12;
      game.rivals[1].reserve = 12;
      wait(36);
      final copy = decodeColony(encodeColony(game));
      expect(copy.invasion!.source, 0);
      expect(encodeColony(copy), encodeColony(game));
      for (var i = 0; i < 600; i++) {
        copy.advance(const Duration(milliseconds: 10));
      }
      wait(6);
      expect(encodeColony(copy), encodeColony(game));
      expect(game.queen.stunnedUntil, greaterThan(0));
      wait(14);
      expect(game.invasion, isNull);
      // Another colony can attack 28 seconds after the last raid ends.
      wait(game.seconds(game.nextInvasion) + 1);
      expect(game.invasion!.source, 1);
    },
  );

  test('A closed passage blocks raiders until it is opened', () {
    startInNest(game);
    final door = game.addRoom(nest.tunnels.first.at + const Spot(-90, 0), 0);
    game.walls.add(door);
    nest.reserve = 12;
    wait(42);
    expect(game.invasion!.entry, door);
    expect(game.invasion!.squad.every((a) => a.room == door), isTrue);
    expect(game.queen.stunnedUntil, 0);
    game.walls.remove(door);
    wait(7);
    expect(game.queen.stunnedUntil, greaterThan(0));
  });

  test('Capturing the attacker recruits the squad and its unhatched brood', () {
    startInNest(game);
    // Count only the rival brood in this test.
    game.autoLay = false;
    game.nextInvasion = 63 * Colony.hz;
    wait(63);
    expect(game.invasion!.source, 0);
    for (var i = 0; i < 4; i++) {
      game.shoot([game.queen], nest.at);
      wait(1);
    }
    // The last two points come from the next acid pulses.
    wait(1);
    expect(nest.captured, isTrue);
    expect(game.invasion, isNull);
    expect(game.workers, nest.workers + 4);
    expect(nest.eggs, 8);
    expect(game.canLayWith(game.recruitedQueen(nest)), isFalse);
    game = decodeColony(encodeColony(game));
    wait(10);
    expect(game.canLayWith(game.recruitedQueen(game.rivals.first)), isTrue);
    wait(10);
    expect(game.workers, nest.workers + 8);
    wait(25);
    expect(game.workers, nest.workers + 12);
    expect(game.hatched, 0);
    expect(game.ants.map((a) => a.id).toSet(), hasLength(game.ants.length));
  });

  test('A saved five-second rival batch keeps its deadline', () {
    final old = jsonDecode(encodeColony(game)) as Json;
    old['broods'] = [
      [0, 4, 5 * Colony.hz, 8 * Colony.hz],
    ];
    final copy = decodeColony(jsonEncode(old));
    copy.advance(const Duration(seconds: 4));
    expect(copy.rivals.first.eggs, 4);
    copy.advance(const Duration(seconds: 1));
    expect(copy.rivals.first.reserve, 4);
  });

  test('Old saves with three rivals gain the new nests', () {
    wait(17);
    final old = jsonDecode(encodeColony(game)) as Json;
    for (final key in ['rivals', 'defenses']) {
      old[key] = (old[key] as List).take(3).toList();
    }
    for (final key in [
      'broods',
      'nextInvasion',
      'nextAttacker',
      'nextRecruit',
    ]) {
      old.remove(key);
    }
    final copy = decodeColony(jsonEncode(old));
    expect(copy.rivals, hasLength(18));
    expect(copy.rivals.first.tunnels.length, nest.tunnels.length);
    copy.advance(const Duration(seconds: 61));
    expect(copy.rivals.last.reserve, 4);
  });
}

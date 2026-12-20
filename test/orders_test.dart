import 'dart:math';

import 'package:ant_life/art/camera.dart';
import 'package:ant_life/art/nest_scene.dart';
import 'package:ant_life/game/colony.dart';
import 'package:ant_life/game/nest.dart';
import 'package:ant_life/game/visit.dart';
import 'package:ant_life/services/device.dart';
import 'package:ant_life/ui/play.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'fixtures.dart';

void main() {
  test('Terrain picks match the perspective camera after orbiting', () {
    for (final yaw in [0.0, .7, pi, -pi / 2]) {
      final cam = Camera(
        const Size(1200, 700),
        surface.above(30),
        yaw,
        .41,
        410,
      );
      for (final point in [ground(620, 76), ground(505, -30), surface]) {
        final hit = cam.groundAt(cam.screen(point))!;
        expect(hit.distanceTo(point), lessThan(.01));
      }
    }
  });

  testWidgets(
    'X stops steering and cancels aiming without grabbing the queen again',
    (tester) async {
      final game = Colony('Deselect', Species.weaver, 42);
      final play = Controls(tester, PointerDeviceKind.mouse);
      await play.start(game, const Size(1200, 700));
      await tester.sendKeyDownEvent(LogicalKeyboardKey.keyW);
      await play.step(500);
      await play.tool('Attack');
      await tester.sendKeyDownEvent(LogicalKeyboardKey.keyX);
      await play.step();
      final stopped = game.queen.at;
      await play.step(600);
      expect(play.scene.selected, isEmpty);
      expect(play.scene.order, Order.select);
      expect(game.queen.at, stopped);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.keyX);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.keyW);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await play.step();
      expect(game.slots, 0);
      expect(play.scene.selected, isEmpty);
    },
  );

  testWidgets(
    'First-person walking stays straight and follows a dig underground',
    (tester) async {
      final game = Colony('Lens', Species.weaver, 42);
      final play = Controls(tester, PointerDeviceKind.mouse);
      await play.start(game, const Size(1200, 700));
      await tester.sendKeyEvent(LogicalKeyboardKey.numpad1);
      await play.step();
      final initial = play.scene.camera;
      expect(initial.viewer, same(game.queen));
      expect(initial.underground, isFalse);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.keyD);
      for (var i = 0; i < 6; i++) {
        await play.step(100);
        expect(play.scene.camera.ahead.dot(initial.right), closeTo(1, .001));
      }
      await tester.sendKeyUpEvent(LogicalKeyboardKey.keyD);
      await play.step();
      expect((game.queen.at - surface).dot(initial.right), greaterThan(60));
      final before = game.queen.at;
      await tester.sendKeyEvent(LogicalKeyboardKey.shiftLeft);
      await play.step(1000);
      expect(game.queen.at.y, greaterThan(before.y));
      expect(play.scene.camera.viewer, same(game.queen));
      expect(play.scene.camera.underground, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await play.step(1000);
      expect(play.scene.camera.underground, isFalse);
      expect(play.scene.camera.viewer, same(game.queen));
      await tester.sendKeyEvent(LogicalKeyboardKey.keyX);
      await play.step();
      expect(play.scene.camera.viewer, isNull);
      expect(play.scene.selected, isEmpty);
    },
  );

  test('The camera follows the queen’s head through a bite and a scoop', () {
    const size = Size(1200, 700);
    final game = Colony('Eyes', Species.weaver, 42);
    startInNest(game);
    final queen = game.queen..heading = 0;
    Camera view() => Camera.antEyes(size, queen, game.species, tick: game.tick);
    final rest = view();
    expect(rest.eye.x - queen.at.x, closeTo(30 + 16 * .38, .001));
    expect(rest.eye.y, queen.at.y - 34);
    queen.biteTick = game.tick - 3;
    final biting = view();
    expect(biting.head!.gape, closeTo(1, .001));
    expect(biting.eye.x, greaterThan(rest.eye.x));
    queen.biteTick = -100;
    game.digStep(queen, heading: 0, down: true);
    game.advance(const Duration(milliseconds: 200));
    final grabbing = view();
    expect(grabbing.eye.x, closeTo(rest.eye.x + 6, .001));
    expect(grabbing.eye.y, rest.eye.y + 16);
    expect(grabbing.head!.gape, 0);
    game.advance(const Duration(milliseconds: 200));
    expect(view().eye.y, lessThan(rest.eye.y));
  });

  testWidgets('1 follows the ant just added to the group', (tester) async {
    final game = Colony('Team', Species.house, 42);
    startInNest(game);
    game.capacity[1] = 1;
    final soldier = Ant(5, 1, network: game.sites)..job = Job(Duty.roam, 1);
    game.ants.add(soldier);
    final play = Controls(tester, PointerDeviceKind.mouse);
    await play.start(game, const Size(1200, 700));
    await play.tool('Add or remove ants');
    await tester.tapAt(play.scene.camera.screen(soldier.at.above(16)));
    await play.step();
    expect(play.scene.selected, {game.queen, soldier});
    await tester.sendKeyEvent(LogicalKeyboardKey.digit1);
    await play.step();
    expect(play.scene.camera.viewer, same(soldier));
    expect(play.scene.camera.head!.radius, 21);
    final before = play.scene.camera.eye;
    await tester.sendKeyDownEvent(LogicalKeyboardKey.keyW);
    await play.step(160);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.keyW);
    await play.step();
    expect(play.scene.camera.viewer, same(soldier));
    expect(play.scene.camera.eye.distanceTo(before), greaterThan(10));
    await tester.sendKeyEvent(LogicalKeyboardKey.digit1);
    await play.step();
    expect(play.scene.camera.viewer, isNull);
    expect(play.scene.selected, {game.queen, soldier});
  });

  for (final kind in [PointerDeviceKind.mouse, PointerDeviceKind.touch]) {
    final mouse = kind == PointerDeviceKind.mouse;
    final size = mouse ? const Size(1200, 700) : const Size(800, 1024);

    testWidgets(
      'Ant eyes follow the selected worker and toggle by ${kind.name}',
      (tester) async {
        final game = Colony('Camera', Species.weaver, 42);
        startInNest(game);
        game.capacity[1] = 1;
        final worker = Ant(1, 1, network: game.sites)..job = Job(Duty.roam, 1);
        game.ants.add(worker);
        final play = Controls(tester, kind);
        await play.start(game, size);
        await tester.tapAt(
          play.scene.camera.screen(worker.at.above(18)),
          kind: kind,
        );
        await play.step();
        expect(play.scene.selected, {worker});
        if (mouse) {
          await tester.sendKeyDownEvent(LogicalKeyboardKey.digit1);
          await tester.sendKeyRepeatEvent(LogicalKeyboardKey.digit1);
          await tester.sendKeyUpEvent(LogicalKeyboardKey.digit1);
          await play.step();
        } else {
          await play.tool('See through ant eyes (1)');
        }
        final eyes = play.scene.camera;
        expect(eyes.viewer, same(worker));
        expect(eyes.underground, isTrue);
        expect(eyes.distance, 0);
        expect(eyes.eye.y, closeTo(worker.at.y - 34 * .61, .001));
        expect(eyes.ahead.x, closeTo(cos(worker.heading), .001));
        expect(eyes.ahead.z, closeTo(sin(worker.heading), .001));
        await tester.dragFrom(
          size.center(Offset.zero),
          const Offset(90, 35),
          kind: kind,
        );
        await play.step();
        expect(play.scene.camera.yaw, isNot(eyes.yaw));
        expect(play.scene.camera.pitch, isNot(eyes.pitch));
        if (mouse) {
          await tester.sendKeyEvent(LogicalKeyboardKey.digit1);
          await play.step();
        } else {
          await play.tool('Exit ant view (1)');
        }
        expect(play.scene.camera.viewer, isNull);
        expect(play.scene.camera.distance, greaterThan(0));
        expect(play.scene.selected, {worker});
      },
    );

    testWidgets('One small downward scoop by ${kind.name}', (tester) async {
      final game = Colony('Slope', Species.weaver, 42);
      final play = Controls(tester, kind);
      await play.start(game, size);
      for (final key in [
        LogicalKeyboardKey.shiftLeft,
        LogicalKeyboardKey.shiftRight,
      ]) {
        final before = game.queen.at;
        final count = game.soil.length;
        if (mouse) {
          await tester.sendKeyDownEvent(key);
          await tester.sendKeyRepeatEvent(key);
          await play.step(900);
          expect(game.queen.at, before);
          expect(game.soil, hasLength(count));
          await tester.sendKeyUpEvent(key);
        } else {
          await play.tool('Dig down one scoop (Shift)');
        }
        await play.step(1000);
        final stopped = game.queen.at;
        expect(stopped.y - before.y, inInclusiveRange(1, 20));
        expect(game.soil, hasLength(count + 10));
        await play.step(1000);
        expect(game.queen.at, stopped);
        expect(game.slots, 0);
      }
    });

    for (final up in [false, true]) {
      for (final side in [-1, 1]) {
        final vertical = up ? 'up' : 'down';
        final direction = side < 0 ? 'left' : 'right';
        testWidgets('Dig $vertical $direction then straight by ${kind.name}', (
          tester,
        ) async {
          final game = Colony('Shaft', Species.weaver, 42);
          startInNest(game);
          final queen = game.queen..job = Job(Duty.roam, 0);
          final play = Controls(tester, kind);
          await play.start(game, size);
          await tester.dragFrom(
            size.center(Offset.zero),
            const Offset(110, 0),
            kind: kind,
          );
          await play.step();
          final start = queen.at;
          final right = play.scene.camera.right;
          final key = up
              ? LogicalKeyboardKey.enter
              : LogicalKeyboardKey.shiftLeft;
          if (mouse) {
            final arrow = side < 0
                ? LogicalKeyboardKey.arrowDown
                : LogicalKeyboardKey.arrowUp;
            for (var tap = 0; tap < 2; tap++) {
              await tester.sendKeyDownEvent(arrow);
              await play.step(80);
              await tester.sendKeyUpEvent(arrow);
              await play.step(60);
            }
            expect(queen.at, start);
            await tester.sendKeyEvent(key);
          } else {
            await play.tool('Dig $vertical $direction');
          }
          await play.step(1000);
          final first = queen.at;
          final delta = first - start;
          expect(delta.dot(right) * side, greaterThan(0));
          expect(delta.dot(play.scene.camera.ahead), closeTo(0, .001));
          expect(delta.y, up ? lessThan(0) : greaterThan(0));
          if (mouse) {
            await tester.sendKeyEvent(key);
          } else {
            await play.tool(
              up ? 'Dig up one scoop (Enter)' : 'Dig down one scoop (Shift)',
            );
          }
          await play.step(1000);
          expect(queen.at.x, first.x);
          expect(queen.at.z, first.z);
          expect(queen.at.y, up ? lessThan(first.y) : greaterThan(first.y));
          expect(game.soil, hasLength(20));
        });
      }
    }

    testWidgets(
      'Tools start hidden and Shift with Down never digs by ${kind.name}',
      (tester) async {
        final game = Colony('Mound', Species.weaver, 42);
        final play = Controls(tester, kind);
        await play.start(game, size);
        expect(play.scene.camera.distance, greaterThan(900));
        expect(find.byIcon(Icons.open_with_rounded), findsNothing);
        expect(find.byTooltip('Lay egg'), findsNothing);
        expect(find.byTooltip('Dig tunnel'), findsNothing);
        await play.tool('Show tools');
        expect(find.byTooltip('Lay egg'), findsOneWidget);
        expect(find.byTooltip('Dig tunnel'), findsOneWidget);
        expect(find.text('Moby Blast'), findsNothing);
        await play.tool('Hide tools');
        expect(find.byTooltip('Dig'), findsNothing);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyT);
        await play.step();
        expect(find.byTooltip('Dig'), findsOneWidget);
        await tester.tapAt(size.center(Offset.zero), kind: kind);
        await play.step();
        expect(find.byTooltip('Dig'), findsNothing);
        await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        await play.step(2000);
        expect(game.slots, 0);
        expect(game.soil, isEmpty);
      },
    );

    testWidgets(
      'One tunnel input tosses ten grains then stops by ${kind.name}',
      (tester) async {
        final game = Colony('Hillside', Species.weaver, 42);
        final play = Controls(tester, kind);
        await play.start(game, size);
        if (mouse) {
          await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
          await play.step(900);
          await tester.sendKeyRepeatEvent(LogicalKeyboardKey.space);
          await play.step(900);
          await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
        } else {
          await play.tool('Dig tunnel');
          await play.step(1800);
        }
        expect(game.soil, hasLength(10));
        expect(find.textContaining('10 grains tossed'), findsOneWidget);
        final stopped = game.queen.at;
        expect(stopped.distanceTo(surface), inInclusiveRange(1, 20));
        await play.step(6000);
        expect(game.queen.at, stopped);
        expect(game.digging.first, 1);
      },
    );

    testWidgets('Walk inside rival nests and leave by ${kind.name}', (
      tester,
    ) async {
      final game = Colony('Guest', Species.weaver, 42);
      final play = Controls(tester, kind);
      await play.start(game, size);
      await play.tool('Enter Clover');
      final visit = game.visit!;
      expect(visit.nest, game.rivals.first);
      await play.step(2600);
      expect(visit.scout.at, NestVisit.arrival);
      expect(find.text('Clover  •  Nursery'), findsOneWidget);
      await tester.tapAt(
        Offset(size.width * .5, size.height * .75),
        kind: kind,
      );
      await play.step(600);
      expect(visit.scout.at.z, greaterThan(NestVisit.arrival.z));
      await tester.tap(find.text('Find queen'), kind: kind);
      await play.step(1000);
      expect(visit.scout.at, NestVisit.arrival);
      await tester.dragFrom(
        size.center(Offset.zero),
        const Offset(95, 25),
        kind: kind,
      );
      await play.step();
      expect(visit.yaw.abs(), greaterThan(.1));
      if (mouse) {
        await tester.sendKeyDownEvent(LogicalKeyboardKey.keyS);
        await play.step(600);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.keyS);
      } else {
        final stick = tester.getCenter(find.byIcon(Icons.open_with_rounded));
        final finger = await tester.startGesture(stick);
        await finger.moveBy(const Offset(0, 40));
        await play.step(600);
        await finger.up();
      }
      expect(visit.scout.at.z, lessThan(NestVisit.arrival.z));
      await tester.tap(find.text('Find queen'), kind: kind);
      await play.step(1200);
      expect(visit.scout.at, NestVisit.arrival);
      await play.tool('Leave nest');
      expect(game.visit, isNull);
      expect(play.scene.selected.single, game.queen);
      await play.tool('World map');
      await play.step(500);
      await tester.tap(find.text('Colonies'), kind: kind);
      await play.step();
      await play.tool('Visit Ember');
      await play.step(500);
      await play.step(2600);
      expect(game.visit!.nest, game.rivals[1]);
      expect(game.visit!.inNursery, isTrue);
      expect(game.rivals[1].hp, game.rivals[1].strength);
      await play.tool('Leave nest');
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'Steer left, wall off the tunnel, then walk through with ${kind.name}',
      (tester) async {
        final game = Colony('Tunnel', Species.weaver, 43);
        startInNest(game);
        final edge = game.addRoom(game.center(0) + const Spot(-285, 0), 0);
        final play = Controls(tester, kind);
        await play.start(game, size);
        TestGesture? stick;
        if (mouse) {
          await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowLeft);
        } else {
          await play.tool('Show tools');
          stick = await tester.startGesture(
            tester.getCenter(find.byIcon(Icons.open_with_rounded)),
          );
          await stick.moveBy(const Offset(-38, 0));
        }
        await play.step(100);
        expect(play.scene.camera.underground, isTrue);
        expect(game.queen.at.x, lessThan(600));
        if (mouse) {
          await tester.sendKeyEvent(LogicalKeyboardKey.space);
        } else {
          await play.tool('Build wall');
        }
        await play.step(2200);
        expect(game.walls, {edge});
        expect(game.queen.room, 0);
        if (mouse) {
          await tester.sendKeyEvent(LogicalKeyboardKey.space);
        } else {
          await play.tool('Dig through wall');
        }
        await play.step(1500);
        expect(game.walls, {edge});
        await play.step(3600);
        expect(game.walls, isEmpty);
        expect(game.queen.room, edge);
        if (mouse) {
          await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowLeft);
        } else {
          await stick!.up();
        }
        await play.step();
        final stopped = game.queen.at;
        await play.step(500);
        expect(game.queen.at, stopped);
        expect(play.scene.camera.underground, isTrue);
        expect(play.scene.digDirection.x, closeTo(-1, .001));
        await play.tool('Dig tunnel');
        expect(game.queen.job?.duty, Duty.dig);
        await play.step(6500);
        expect(game.queen.room, edge);
        expect(game.queen.at.x, lessThan(stopped.x));
        expect(game.queen.at.distanceTo(stopped), lessThan(46));
        expect(game.queen.job!.waitingForGrain, isTrue);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('Pick an exact attack target and deselect by ${kind.name}', (
      tester,
    ) async {
      final game = Colony('Hunter', Species.weaver, 42)..nextVisitor = 100000;
      final play = Controls(tester, kind);
      await play.start(game, size);
      expect(find.text('30/30'), findsNothing);
      await play.tool('Show tools');
      expect(find.text('30/30'), findsOneWidget);
      final clover = game.rivals.first;
      final guard = clover.defenders.last;
      await play.tool('Attack');
      expect(play.scene.order, Order.attack);
      expect(game.queen.job, isNull);
      await tester.tapAt(
        play.scene.camera.screen(guard.at.above(18)),
        kind: kind,
      );
      await play.step();
      expect(game.queen.job?.foeId, guard.id);
      expect(play.scene.order, Order.select);
      if (mouse) {
        await tester.sendKeyEvent(LogicalKeyboardKey.keyX);
        await play.step();
      } else {
        await play.tool('Deselect ants (X)');
      }
      expect(play.scene.selected, isEmpty);
      expect(game.queen.job?.foeId, guard.id);
      await play.step(3600);
      expect(guard.stunnedUntil, greaterThan(0));
      expect(guard.hp, 6);
      expect(clover.hp, clover.strength);
      await play.tool('Select queen');
      await play.tool('Return to nest');
      await play.step(5000);
      expect(game.queen.at, surface);
      await play.tool('Attack');
      await tester.tapAt(play.scene.camera.screen(clover.flag), kind: kind);
      await play.step();
      expect(game.queen.job?.duty, Duty.raid);
      expect(game.queen.job?.room, 0);
      await play.tool('Return to nest');
      await play.step(1000);
      await play.tool('Attack');
      // Turn left to bring the seed pod fully on screen in portrait mode.
      await tester.dragFrom(
        size.center(Offset.zero),
        const Offset(65, 0),
        kind: kind,
      );
      await play.step();
      final pod = play.scene.camera.screen(podCenter(0));
      expect((Offset.zero & size).contains(pod), isTrue);
      await tester.tapAt(pod, kind: kind);
      await play.step(2000);
      expect(game.openedPods, contains((0, 0)));
      expect(tester.takeException(), isNull);
    });

    testWidgets('Home recalls just the selected ants by ${kind.name}', (
      tester,
    ) async {
      final game = Colony('Home', Species.weaver, 42);
      startInNest(game);
      final room = game.addRoom(game.center(0) + const Spot(-285, 0), 0);
      final worker = Ant(1, room, network: game.sites)
        ..job = Job(Duty.roam, room);
      final other = Ant(2, room, network: game.sites)
        ..job = Job(Duty.roam, room);
      game.ants.addAll([worker, other]);
      game.queen
        ..room = room
        ..at = game.center(room);
      final play = Controls(tester, kind);
      await play.start(game, size);
      await play.tool('Select all');
      await play.tool('Return to nest');
      expect(game.ants.every((a) => a.path.last == 0), isTrue);
      await play.step(2100);
      expect(game.ants.every((a) => a.room == 0), isTrue);
      await play.tool('Select queen');
      game.tunnel(game.queen, heading: 0);
      await play.step(6300);
      final remote = game.queen.room;
      other
        ..room = remote
        ..at = game.center(remote)
        ..job = Job(Duty.roam, remote)
        ..path.clear();
      await play.tool('Return to nest');
      await play.step(2500);
      expect(game.queen.room, 0);
      expect(other.room, remote);
      expect(other.job?.duty, Duty.roam);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Pick a red ant underground by ${kind.name}', (tester) async {
      final game = Colony('Tunnel', Species.weaver, 43)..nextVisitor = 100000;
      startInNest(game);
      game.rivals.first.reserve = 12;
      game.advance(const Duration(milliseconds: 36500));
      final play = Controls(tester, kind);
      await play.start(game, size);
      await tester.tap(find.text('Defend'), kind: kind);
      await play.step();
      await play.tool('Attack');
      final wave = game.invasion!;
      final raider = wave.squad.first;
      await tester.tapAt(
        play.scene.camera.screen(raider.at.above(18)),
        kind: kind,
      );
      await play.step();
      expect(game.queen.job?.foeId, raider.id);
      expect(game.queen.job?.room, wave.entry);
      await play.step(1400);
      expect(wave.squad, contains(raider));
      expect(raider.hp, raider.maximum - 4);
      expect(tester.takeException(), isNull);
    });

    testWidgets('The egg button follows each queen at 4× with ${kind.name}', (
      tester,
    ) async {
      final game = Colony('Nursery', Species.weaver, 42)..nextVisitor = 100000;
      startInNest(game);
      game.autoLay = false;
      final second = Ant(-10000, 0, network: game.sites, royal: true);
      game.ants.add(second);
      final play = Controls(tester, kind);
      await play.start(game, size);
      await play.tool('Change speed');
      await play.tool('Change speed');
      await play.tool('Lay egg');
      expect(find.text('25s'), findsOneWidget);
      await play.step(1000);
      expect(find.text('21s'), findsOneWidget);
      await play.tool('Select all');
      expect(find.text('21s'), findsNothing);
      await play.tool('Lay egg');
      expect(game.eggs, hasLength(2));
      expect(second.eggReadyAt, greaterThan(game.queen.eggReadyAt));
      await play.step(4800);
      await play.tool('Lay egg');
      expect(game.eggs, hasLength(2));
      await play.step(400);
      await play.tool('Lay egg');
      expect(game.eggs, hasLength(3));
      await play.step(8750);
      expect(game.hatched, 1);
      expect(game.eggs, hasLength(2));
    });

    testWidgets('Scout a nursery and defend underground by ${kind.name}', (
      tester,
    ) async {
      final game = Colony('Tunnel', Species.weaver, 43)..nextVisitor = 100000;
      startInNest(game);
      final play = Controls(tester, kind);
      await play.start(game, size);
      await play.tool('World map');
      await play.step(500);
      await tester.tap(find.text('Colonies'), kind: kind);
      await play.step();
      await play.tool('Watch Clover');
      await play.step(500);
      await play.step();
      expect(
        play.scene.camera.focus,
        game.rivals.first.tunnels[1].at.above(20),
      );
      await tester.tap(find.text('Leave Clover'), kind: kind);
      await play.step();
      game.rivals.first.reserve = 12;
      await play.step(31000);
      await tester.tap(find.text('Defend'), kind: kind);
      await play.step();
      expect(game.queen.job?.duty, Duty.defend);
      expect(game.laid, 2);
      expect(game.canLay, isFalse);
      // Let the attackers emerge from under the top HUD into the open.
      await play.step(5000);
      await play.tool('Shoot acid');
      final wave = game.invasion!;
      final count = wave.squad.length;
      final target = wave.squad.first.at.above(18);
      await tester.tapAt(play.scene.camera.screen(target), kind: kind);
      await play.step(100);
      expect(game.shots, isNotEmpty);
      await play.step(550);
      expect(wave.squad.length, count);
      expect(wave.squad.first.acidHits, isNotEmpty);
      expect(wave.squad.first.hp, lessThan(wave.squad.first.maximum));
      expect(tester.takeException(), isNull);
    });

    testWidgets('Dig, turn, raise queens and raid by ${kind.name}', (
      tester,
    ) async {
      final game = Colony('Frontier', Species.weaver, 42)..autoLay = false;
      final play = Controls(tester, kind);
      await play.start(game, size);
      Future<void> tunnel() async {
        for (var i = 0; i < Colony.chamberGrains; i++) {
          if (mouse) {
            await tester.sendKeyEvent(LogicalKeyboardKey.space);
          } else {
            await play.tool('Dig tunnel');
          }
          await play.step(900);
          expect(game.soil, isNotEmpty);
          if (i == 0) {
            final ant = play.scene.selected.first;
            expect(ant.job!.waitingForGrain, isTrue);
            final stopped = ant.at;
            await play.step(1200);
            expect(ant.at, stopped);
          }
        }
      }

      await tunnel();
      expect(game.queen.room, 0);
      await tunnel();
      final first = game.queen.room;
      expect(first, starterSites.length);
      await tester.dragFrom(
        size.center(Offset.zero),
        const Offset(220, 0),
        kind: kind,
      );
      await play.step();
      await tunnel();
      final second = game.queen.room;
      expect(second, first + 1);
      final a = game.center(first) - game.center(0);
      final b = game.center(second) - game.center(first);
      expect(a.unit.dot(b.unit).abs(), lessThan(.35));
      game.nextInvasion = game.nextVisitor = 100000;
      for (var i = 0; i < 10; i++) {
        if (i > 0) game.advance(const Duration(seconds: 25));
        expect(game.lay(), isTrue);
      }
      await play.step(60100);
      await play.tool('Select queen');
      expect(play.scene.selected.single, game.queens.last);
      await play.tool('Lay egg');
      expect(game.eggs.single.room, game.queens.last.room);
      await play.tool('World map');
      await play.step(500);
      await tester.tap(find.text('Raid Clover'), kind: kind);
      await play.step();
      await play.step(500);
      expect(game.queens.last.job?.duty, Duty.raid);
      await play.tool('Select all');
      await play.tool('Shoot acid');
      final clover = game.rivals.first;
      await tester.tapAt(play.scene.camera.screen(clover.flag), kind: kind);
      await play.step(550);
      expect(clover.hp, lessThan(clover.strength));
      await play.step(1000);
      expect(clover.captured, isTrue);
      expect(find.text('Dig to Clover'), findsOneWidget);
      await play.tool('Connect Clover');
      expect(clover.diggingUntil, isNull);
      expect(game.walls.contains(clover.room), isFalse);
      expect(play.scene.selected.single, game.recruitedQueen(clover));
      await play.tool('World map');
      await play.step(500);
      await tester.tap(find.text('Visit Clover'), kind: kind);
      await play.step();
      await play.step(500);
      await play.step();
      expect(play.scene.camera.underground, isTrue);
      final recruit = game.recruitedQueen(clover);
      expect(play.scene.selected.single, recruit);
      await tunnel();
      expect(game.sites[recruit.room].parent, isNot(clover.room));
      expect(tester.takeException(), isNull);
    });

    testWidgets('Steer, orbit, pick and shoot in 3D with ${kind.name}', (
      tester,
    ) async {
      final game = Colony('Walk', Species.weaver, 42);
      final play = Controls(tester, kind);
      await play.start(game, size);
      await play.tool('Show tools');
      final stick = tester.getCenter(find.byIcon(Icons.open_with_rounded));
      final drag = await tester.startGesture(stick, kind: kind);
      await drag.moveBy(const Offset(0, -38));
      await play.step(4000);
      await drag.up();
      await play.step();
      expect(game.queen.at.z, closeTo(600, 1));
      expect(game.queen.at.x, 600);
      final cam = play.scene.camera;
      expect(cam.focus.z, game.queen.at.z);
      final pod = podCenter(0, 2);
      await play.tool('Shoot acid');
      await tester.tapAt(cam.screen(pod), kind: kind);
      await play.step(550);
      expect(game.openedPods, {(0, 2)});
      await play.step(600);
      final end = Offset(size.width * .57, size.height * .54);
      await tester.dragFrom(
        end - const Offset(90, 90),
        const Offset(90, 90),
        kind: kind,
      );
      await play.step();
      expect(
        (cam.screen(game.shots.single.target) - end).distance,
        lessThan(1),
      );
      await play.tool('Shoot acid');
      await tester.dragFrom(
        size.center(Offset.zero),
        const Offset(210, 0),
        kind: kind,
      );
      await play.step();
      expect(play.scene.camera.yaw.abs(), greaterThan(1));
      final hit = Offset(size.width * .68, size.height * .44);
      final target = play.scene.camera.groundAt(hit)!;
      await tester.tapAt(hit, kind: kind);
      await play.step(2600);
      expect(game.queen.at.distanceTo(target), lessThan(.1));
      await play.tool('Return to nest');
      await play.step(6000);
      expect(game.queen.at, surface);
      if (mouse) {
        await tester.sendKeyDownEvent(LogicalKeyboardKey.keyW);
        await play.step(1000);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.keyW);
        await play.step();
        expect(game.queen.at.x, lessThan(500));
        await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
        await play.step();
        expect(play.scene.order, Order.aim);
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('Pick 3D ants and order a group with ${kind.name}', (
      tester,
    ) async {
      final game = Colony('Nest', Species.house, 123);
      game.capacity.setRange(0, 3, [1, 1, 1]);
      game.ants[0] = Ant(0, 0);
      final left = Ant(1, 1), right = Ant(2, 2);
      game.ants.addAll([left, right]);
      final play = Controls(tester, kind);
      await play.start(game, size);
      final cam = play.scene.camera;
      expect(cam.underground, isTrue);
      Offset body(Ant ant) => cam.screen(ant.at.above(18));
      Future<void> tap(Ant ant) async {
        await tester.tapAt(body(ant), kind: kind);
        await play.step();
      }

      await tap(left);
      expect(play.scene.selected, {left});
      if (mouse) {
        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      } else {
        await play.tool('Add or remove ants');
      }
      await tap(right);
      expect(play.scene.selected, {left, right});
      await tap(left);
      expect(play.scene.selected, {right});
      if (mouse) {
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      } else {
        await tap(right);
      }
      final bounds = Rect.fromPoints(body(left), body(game.queen)).inflate(40);
      await tester.dragFrom(
        bounds.topLeft,
        bounds.bottomRight - bounds.topLeft,
        kind: kind,
      );
      await play.step();
      if (mouse) {
        await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      } else {
        await play.tool('Add or remove ants');
      }
      expect(play.scene.selected, {left, game.queen});
      expect(game.ants.any((a) => a.job?.digging == true), isFalse);
      await play.tool('Move');
      await tester.tapAt(cam.screen(game.center(2)), kind: kind);
      await play.step();
      expect(game.queen.job?.duty, Duty.move);
      expect(left.job?.duty, Duty.move);
      expect(right.job, isNull);
      await play.tool('Select all');
      await play.tool('Gather water');
      expect(game.ants.every((a) => a.job?.duty == Duty.water), isTrue);
      await play.tool('Return to automatic work');
      expect(play.scene.selected, isEmpty);
      expect(game.ants.every((a) => a.job?.manual != true), isTrue);
      expect(tester.takeException(), isNull);
    });
  }
}

class Controls {
  Controls(this.tester, this.kind);
  final WidgetTester tester;
  final PointerDeviceKind kind;
  NestScene get scene {
    final view = tester.widget<CustomPaint>(
      find.byWidgetPredicate((w) => w is CustomPaint && w.painter is NestScene),
    );
    return view.painter! as NestScene;
  }

  Future<void> start(Colony game, Size size) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Play(colony: game, device: Device()),
      ),
    );
    await step();
    await step();
  }

  Future<void> step([int ms = 50]) => tester.pump(Duration(milliseconds: ms));
  Future<void> tool(String hint) async {
    if (find.byTooltip(hint).evaluate().isEmpty &&
        find.byTooltip('Show tools').evaluate().isNotEmpty) {
      await tester.tap(find.byTooltip('Show tools'), kind: kind);
      await step();
    }
    await tester.tap(find.byTooltip(hint), kind: kind);
    await step();
  }
}

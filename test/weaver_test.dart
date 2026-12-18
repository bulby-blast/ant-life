import 'package:ant_life/game/weaver.dart';
import 'package:ant_life/main.dart';
import 'package:ant_life/services/device.dart';
import 'package:ant_life/ui/controls.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Each egg gets five seconds, even across a save', () {
    var nest = WeaverNest()..lay();
    nest.advance(const Duration(seconds: 2));
    nest.dig();
    nest.lay();
    nest = WeaverNest.decode(nest.encode());
    expect(nest.queen.cell, const Cell(0, 2));
    expect(nest.tunnels, contains(nest.queen.cell));
    nest.advance(const Duration(milliseconds: 2999));
    expect(nest.eggs, hasLength(2));
    expect(nest.workers, isEmpty);
    nest.advance(const Duration(milliseconds: 1));
    expect(nest.workers.single.cell, const Cell(0, 1));
    expect(nest.eggs.single.cell, const Cell(0, 2));
    nest.advance(const Duration(seconds: 2));
    expect(nest.workers, hasLength(2));
    expect(nest.eggs, isEmpty);
    nest.advance(const Duration(minutes: 1));
    for (final worker in nest.workers) {
      expect(nest.tunnels, contains(worker.cell));
    }
  });

  test('One scoop gives ten grains and one step at both frame rates', () {
    for (final fps in [20, 125]) {
      final nest = WeaverNest()..dig();
      for (var i = 0; i < fps; i++) {
        nest.advance(Duration(milliseconds: 1000 ~/ fps));
      }
      expect(nest.queen.cell, const Cell(0, 2));
      expect(nest.queen.remaining, 0);
      expect(nest.tunnels, hasLength(10));
      expect(nest.bursts.single.particles, 10);
      nest.advance(const Duration(seconds: 10));
      expect(nest.bursts, isEmpty);
      expect(nest.queen.cell, const Cell(0, 2));
    }
  });

  test('Dig far past the starting nest and branch in either direction', () {
    for (final direction in [Direction.left, Direction.right]) {
      final nest = WeaverNest();
      nest.steer(Direction.down);
      expect(nest.queen.cell, const Cell(0, 1));
      void digStraight() {
        for (var i = 0; i < 1001; i++) {
          nest.dig();
          nest.advance(const Duration(milliseconds: 300));
        }
      }

      digStraight();
      expect(nest.queen.cell.y, greaterThan(1000));
      nest.steer(direction);
      digStraight();
      expect(nest.queen.cell.x * direction.delta.x, greaterThan(1000));
      expect(nest.tunnels, contains(nest.queen.cell));
    }
  });

  test('Acid travels along open tunnels and bursts at the first soil', () {
    final nest = WeaverNest();
    nest.queen.facing = Direction.right;
    nest.shoot();
    nest.advance(const Duration(milliseconds: 479));
    expect(nest.tunnels, isNot(contains(const Cell(3, 1))));
    nest.advance(const Duration(milliseconds: 1));
    expect(nest.tunnels, contains(const Cell(3, 1)));
    expect(nest.shots, isEmpty);
    expect(nest.bursts.single.kind, BurstKind.acid);
    expect(nest.queen.cell, const Cell(0, 1));
    nest.steer(Direction.up);
    nest.shoot();
    nest.dig();
    nest.advance(const Duration(seconds: 1));
    expect(nest.queen.cell, const Cell(0, 0));
    expect(nest.tunnels.any((p) => p.y < 0), isFalse);
  });

  for (final kind in [PointerDeviceKind.touch, PointerDeviceKind.mouse]) {
    testWidgets('2D nest controls, timer and pause using ${kind.name}', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = kind == PointerDeviceKind.touch
          ? const Size(800, 1024)
          : const Size(1280, 720);
      addTearDown(tester.view.reset);
      final device = Device();
      Future<void> tap(String name) async {
        await tester.tap(find.text(name), kind: kind);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
      }

      await tester.pumpWidget(AntLife(device: device));
      await tap('Continue');
      await tap('Play 2D');
      final game = device.weaver!;
      await tap('Dig');
      expect(game.queen.cell, const Cell(0, 2));
      await tap('Acid');
      expect(game.tunnels, contains(const Cell(0, 3)));
      await tap('Egg');
      expect(game.eggs, hasLength(1));
      await tester.tap(find.byTooltip('Pause'), kind: kind);
      await tester.pump();
      await tester.pump(const Duration(seconds: 6));
      expect(game.workers, isEmpty);
      await tap('Resume');
      await tester.pump(const Duration(seconds: 5));
      expect(game.workers, hasLength(1));
      await tester.tapAt(
        tester.getCenter(find.byType(Joystick)) + const Offset(40, 0),
        kind: kind,
      );
      await tap('Dig');
      expect(game.queen.cell, const Cell(1, 2));
      await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump(const Duration(milliseconds: 300));
      expect(game.queen.cell, const Cell(0, 4));
      await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyE);
      expect(game.shots, hasLength(1));
      expect(game.eggs, hasLength(1));
      await tester.tap(find.byTooltip('Pause'), kind: kind);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tap('Main menu');
      await tester.pump(const Duration(milliseconds: 400));
      await tap('Continue 2D');
      expect(device.weaver, same(game));
      expect(device.saved, isNull);
      final before = game.queen.cell;
      await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
      await tester.pump(const Duration(seconds: 1));
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.space);
      await tester.pump(const Duration(seconds: 1));
      await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
      expect(game.queen.cell, before + Direction.down.delta);
      final press = await tester.startGesture(
        tester.getCenter(find.text('Dig')),
        kind: kind,
      );
      await tester.pump(const Duration(milliseconds: 550));
      await tester.pump(const Duration(seconds: 1));
      await press.up();
      final end = game.queen.cell;
      expect(end.y, before.y + 2);
      await tester.pump(const Duration(seconds: 1));
      expect(game.queen.cell, end);
      game.queen.facing = Direction.left;
      if (kind == PointerDeviceKind.mouse) {
        await tester.sendKeyEvent(LogicalKeyboardKey.shiftLeft);
        expect(game.queen.cell, end);
        await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftRight);
        expect(game.queen.cell, end);
        await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowDown);
        await tester.pump(const Duration(seconds: 1));
        await tester.sendKeyRepeatEvent(LogicalKeyboardKey.arrowDown);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowDown);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftRight);
      } else {
        await tap('Moby Blast');
      }
      await tester.pump(const Duration(seconds: 1));
      expect(game.queen.cell, end + Direction.down.delta);
      expect(game.queen.facing, Direction.down);
    });
  }
}

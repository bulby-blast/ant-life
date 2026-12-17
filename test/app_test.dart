import 'package:ant_life/game/colony.dart';
import 'package:ant_life/main.dart';
import 'package:ant_life/services/device.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final kind in [PointerDeviceKind.touch, PointerDeviceKind.mouse]) {
    testWidgets(
      'Start, dig, lay, pause, explore and resume using ${kind.name}',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = kind == PointerDeviceKind.touch
            ? const Size(800, 1024)
            : const Size(1280, 720);
        addTearDown(tester.view.reset);
        final device = Device();
        Future<void> step([int ms = 400]) async {
          await tester.pump();
          await tester.pump(Duration(milliseconds: ms));
        }

        Future<void> tap(String text) async {
          await tester.tap(
            ['Dig', 'Lay egg'].contains(text)
                ? find.byTooltip(text)
                : find.text(text),
            kind: kind,
          );
          await step();
        }

        await tester.pumpWidget(AntLife(device: device));
        if (kind == PointerDeviceKind.touch) {
          await tap('Continue');
        } else {
          await step(3001);
        }
        await tap('Play');
        await tap('Bull ant');
        await tap('Start colony');
        await step();
        await tap('Dig');
        await step(2500);
        await tap('Lay egg');
        final game = device.saved!;
        expect(game.species.title, 'Bull ant');
        expect(game.eggs, hasLength(1));
        await tester.tap(find.byTooltip('Pause'), kind: kind);
        await step();
        final tick = game.tick;
        await step(3000);
        expect(game.tick, tick);
        await tap('Resume');
        await tester.tap(find.byTooltip('World map'), kind: kind);
        await step();
        await tap('Nest');
        await step(15000);
        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await step();
        expect(game.attacking, isTrue);
        await step(9000);
        expect(game.workers, 1);
        await tester.tap(find.byTooltip('Pause'), kind: kind);
        await step();
        await tap('Main menu');
        await tap('Continue');
        expect(device.saved, same(game));
        expect(tester.takeException(), isNull);
      },
    );
  }
}

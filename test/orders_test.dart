import 'package:ant_life/art/nest_scene.dart';
import 'package:ant_life/game/colony.dart';
import 'package:ant_life/game/nest.dart';
import 'package:ant_life/services/device.dart';
import 'package:ant_life/ui/play.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  for (final kind in [PointerDeviceKind.mouse, PointerDeviceKind.touch]) {
    testWidgets('Individual, group and rectangle controls with ${kind.name}', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1200, 700);
      addTearDown(tester.view.reset);
      final c = Colony('test', Species.house, 123);
      c.capacity.setRange(0, 3, [1, 1, 1]);
      c.ants[0] = Ant(0, 0);
      final left = Ant(1, 1);
      final right = Ant(2, 2);
      c.ants.addAll([left, right]);
      await tester.pumpWidget(
        MaterialApp(
          home: Play(colony: c, device: Device()),
        ),
      );
      Future<void> step() => tester.pump(const Duration(milliseconds: 50));
      await step();
      await step();
      Set<Ant> chosen() {
        final view = tester.widget<CustomPaint>(
          find.byWidgetPredicate(
            (w) => w is CustomPaint && w.painter is NestScene,
          ),
        );
        return (view.painter! as NestScene).selected;
      }

      Future<void> tool(String hint) async {
        await tester.tap(find.byTooltip(hint), kind: kind);
        await step();
      }

      Future<void> tap(Ant ant) async {
        await tester.tapAt(Offset(ant.at.x, ant.at.y - 12), kind: kind);
        await step();
      }

      await tap(left);
      expect(chosen(), {left});
      final mouse = kind == PointerDeviceKind.mouse;
      if (mouse) {
        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      } else {
        await tool('Add or remove ants');
      }
      await tap(right);
      expect(chosen(), {left, right});
      await tap(left);
      expect(chosen(), {right});
      if (mouse) {
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      } else {
        await tool('Add or remove ants');
      }
      await tester.dragFrom(
        const Offset(260, 260),
        const Offset(440, 180),
        kind: kind,
      );
      await step();
      if (mouse) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      expect(chosen(), {left, c.queen});
      await tool('Move');
      await tester.tapAt(const Offset(175, 215), kind: kind);
      await step();
      expect(c.queen.job?.duty, Duty.move);
      expect(left.job?.duty, Duty.move);
      expect(right.job, isNull);
      await tool('Select all');
      await tool('Gather water');
      expect(c.ants.every((a) => a.job?.duty == Duty.water), isTrue);
      await tool('Return to automatic work');
      expect(chosen(), isEmpty);
      expect(c.ants.every((a) => a.job?.manual != true), isTrue);
      expect(tester.takeException(), isNull);
    });
  }
}

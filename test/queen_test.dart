import 'package:ant_life/art/insects.dart';
import 'package:ant_life/game/colony.dart';
import 'package:ant_life/game/nest.dart';
import 'package:ant_life/game/weaver.dart';
import 'package:ant_life/main.dart';
import 'package:ant_life/services/device.dart';
import 'package:ant_life/ui/choose_queen.dart';
import 'package:ant_life/ui/controls.dart';
import 'package:ant_life/ui/play.dart';
import 'package:ant_life/ui/queen_cover.dart';
import 'package:ant_life/ui/weaver_play.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MemoryStore extends Fake implements SharedPreferencesAsync {
  final values = <String, String>{};

  @override
  Future<bool?> getBool(String key) async => null;
  @override
  Future<String?> getString(String key) async => values[key];
  @override
  Future<void> setString(String key, String value) async {
    values[key] = value;
  }
}

void main() {
  test('match common, scientific and partial species names', () {
    for (final type in Species.values) {
      expect(Species.match(type.title), type);
      expect(Species.match(type.scientificName), type);
    }
    expect(Species.match('   GREEN-tree  ant '), Species.weaver);
    expect(Species.match('red bull'), Species.bull);
    expect(Species.match('Tapinoma'), Species.house);
    expect(Species.match('g'), isNull);
    expect(Species.match('unknown'), isNull);
  });

  test('play counts survive reloads and do not count autosaves', () async {
    final storage = MemoryStore();
    final device = Device(storage);
    final bull = Colony('Twig', Species.bull, 1);
    await device.enterColony(bull);
    await device.enterColony(bull);
    final house = Colony('Nut', Species.house, 2);
    await device.enterColony(house);
    for (var i = 0; i < 5; i++) {
      await device.save(house);
    }
    final next = Device(storage);
    await next.load();
    expect(next.lastSpecies, Species.house);
    expect(next.favourite, Species.bull);
    await next.enterWeaver(WeaverNest());
    final again = Device(storage);
    await again.load();
    expect(again.resume2D, isTrue);
    expect(again.lastSpecies, Species.weaver);
    expect(again.favourite, Species.bull);
    await again.enterColony(again.saved!);
    expect(again.resume2D, isFalse);
    expect(again.favourite, Species.house);
  });

  test('existing saves work without play history', () async {
    final storage = MemoryStore();
    await Device(storage).save(Colony('Twig', Species.house, 7));
    final next = Device(storage);
    await next.load();
    expect(next.lastSpecies, Species.house);
    expect(next.favourite, Species.house);
  });

  testWidgets('favourite comes first, search changes preview and colony', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1024, 768);
    addTearDown(tester.view.reset);
    final device = Device();
    final bull = Colony('Twig', Species.bull, 3);
    await device.enterColony(bull);
    await device.enterColony(bull);
    await device.enterColony(Colony('Bud', Species.weaver, 2));
    await tester.pumpWidget(AntLife(device: device));
    await tester.pump(const Duration(seconds: 4));
    await tester.tap(find.text('New 3D colony'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    Iterable<QueenPortrait> portraits() => tester
        .widgetList<CustomPaint>(
          find.descendant(
            of: find.byType(ChooseQueen),
            matching: find.byType(CustomPaint),
          ),
        )
        .map((widget) => widget.painter)
        .whereType<QueenPortrait>();
    expect(portraits().first.type, Species.bull);
    expect(portraits().last.type, Species.bull);
    expect(find.textContaining('Most played'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'Oak');
    final search = find.byType(TextField).last;
    await tester.enterText(search, 'dragon');
    await tester.pump();
    expect(portraits().where((p) => p.closeUp), isEmpty);
    final button = find.widgetWithText(GameButton, 'Start over');
    expect(tester.widget<GameButton>(button).onTap, isNull);
    await tester.enterText(search, 'Tapinoma sessile');
    await tester.pump();
    expect(portraits().last.type, Species.house);
    await tester.tap(button);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(device.saved!.name, 'Oak');
    expect(device.saved!.species, Species.house);
  });

  for (final in2D in [false, true]) {
    testWidgets(
      'cover resumes the last save with both modes available (2D = $in2D)',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = in2D
            ? const Size(800, 1024)
            : const Size(1280, 720);
        addTearDown(tester.view.reset);
        final device = Device();
        final nest = WeaverNest();
        final colony = Colony('Twig', Species.bull, 5);
        await device.enterWeaver(nest);
        await device.enterColony(colony);
        if (in2D) await device.enterWeaver(nest);
        await tester.pumpWidget(AntLife(device: device));
        if (in2D) await tester.pump(const Duration(seconds: 4));
        final cover = find.byType(QueenCover);
        expect(
          tester.widget<QueenCover>(cover).species,
          in2D ? Species.weaver : Species.bull,
        );
        await tester.tap(
          cover,
          kind: in2D ? PointerDeviceKind.touch : PointerDeviceKind.mouse,
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        if (in2D) {
          expect(
            tester.widget<WeaverPlay>(find.byType(WeaverPlay)).nest,
            same(nest),
          );
        } else {
          expect(tester.widget<Play>(find.byType(Play)).colony, same(colony));
        }
        expect(device.saved, same(colony));
        expect(device.weaver, same(nest));
      },
    );
  }
}

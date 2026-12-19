import 'package:ant_life/art/insects.dart';
import 'package:ant_life/game/colony.dart';
import 'package:ant_life/game/nest.dart';
import 'package:ant_life/main.dart';
import 'package:ant_life/services/device.dart';
import 'package:ant_life/ui/choose_queen.dart';
import 'package:ant_life/ui/controls.dart';
import 'package:ant_life/ui/play.dart';
import 'package:ant_life/ui/queen_cover.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MemoryStore extends Fake implements SharedPreferencesAsync {
  MemoryStore({this.failRemoval = false});
  final values = <String, String>{};
  final bool failRemoval;

  @override
  Future<bool?> getBool(String key) async => null;
  @override
  Future<String?> getString(String key) async => values[key];
  @override
  Future<void> setString(String key, String value) async {
    values[key] = value;
  }

  @override
  Future<void> remove(String key) async {
    if (failRemoval) throw StateError('Storage unavailable');
    values.remove(key);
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
    await next.enterColony(next.saved!);
    expect(next.favourite, Species.house);
  });

  test('existing saves work without play history', () async {
    final storage = MemoryStore();
    await Device(storage).save(Colony('Twig', Species.house, 7));
    final next = Device(storage);
    await next.load();
    expect(next.lastSpecies, Species.house);
    expect(next.favourite, Species.house);
  });

  test('deleting waits for autosave and keeps species history', () async {
    final storage = MemoryStore();
    final device = Device(storage);
    final colony = Colony('Twig', Species.bull, 1);
    await device.enterColony(colony);
    final autosave = device.save(colony);
    expect(await device.deleteColony(colony), isTrue);
    await autosave;
    final reopened = Device(storage);
    await reopened.load();
    expect(reopened.saved, isNull);
    expect(reopened.favourite, Species.bull);
  });

  test('a stale menu cannot delete a different colony', () async {
    final storage = MemoryStore();
    final first = Device(storage);
    final colony = Colony('Twig', Species.bull, 1);
    await first.save(colony);
    await Device(storage).save(Colony('Twig', Species.bull, 2));
    expect(await first.deleteColony(colony), isFalse);
    final reopened = Device(storage);
    await reopened.load();
    expect(reopened.saved!.seed, 2);
  });

  testWidgets('failed deletion leaves the colony playable', (tester) async {
    final storage = MemoryStore(failRemoval: true);
    final device = Device(storage)..sound = false;
    final colony = Colony('Twig', Species.bull, 1);
    await device.enterColony(colony);
    await tester.pumpWidget(AntLife(device: device));
    await tester.pump(const Duration(seconds: 4));
    for (final text in ['Delete colony', 'Delete forever']) {
      await tester.tap(find.text(text));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
    }
    expect(find.textContaining('Couldn’t delete Twig'), findsOneWidget);
    expect(find.text('Continue'), findsOneWidget);
    expect(device.saved, same(colony));
    expect(storage.values, contains(Device.key));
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
    await tester.tap(find.text('New colony'));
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

  for (final kind in [PointerDeviceKind.mouse, PointerDeviceKind.touch]) {
    testWidgets('keep or delete a colony from the menu with ${kind.name}', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = kind == PointerDeviceKind.touch
          ? const Size(800, 1024)
          : const Size(1280, 720);
      addTearDown(tester.view.reset);
      final device = Device();
      final colony = Colony('Twig', Species.bull, 5);
      await device.enterColony(colony);
      await tester.pumpWidget(AntLife(device: device));
      await tester.pump(const Duration(seconds: 4));
      Future<void> tap(String text) async {
        await tester.tap(find.text(text), kind: kind);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
      }

      await tap('Delete colony');
      expect(find.text('Twig  •  Bull ant'), findsOneWidget);
      await tap('Keep colony');
      expect(device.saved, same(colony));
      await tap('Delete colony');
      await tap('Delete forever');
      expect(device.saved, isNull);
      expect(find.byType(QueenCover), findsNothing);
      expect(find.text('Delete colony'), findsNothing);
      expect(find.text('Continue'), findsNothing);
      await tap('Play');
      expect(find.text('Start colony'), findsOneWidget);
    });

    testWidgets('cover resumes the saved colony with ${kind.name}', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = kind == PointerDeviceKind.touch
          ? const Size(800, 1024)
          : const Size(1280, 720);
      addTearDown(tester.view.reset);
      final device = Device();
      final colony = Colony('Twig', Species.bull, 5);
      await device.enterColony(colony);
      await tester.pumpWidget(AntLife(device: device));
      if (kind == PointerDeviceKind.touch) {
        await tester.pump(const Duration(seconds: 4));
      }
      final cover = find.byType(QueenCover);
      expect(tester.widget<QueenCover>(cover).species, Species.bull);
      await tester.tap(cover, kind: kind);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.widget<Play>(find.byType(Play)).colony, same(colony));
      expect(device.saved, same(colony));
    });
  }
}

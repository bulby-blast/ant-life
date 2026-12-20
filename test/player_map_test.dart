import 'package:ant_life/game/colony.dart';
import 'package:ant_life/game/friendship.dart';
import 'package:ant_life/game/nest.dart';
import 'package:ant_life/services/friends.dart';
import 'package:ant_life/ui/player_map.dart';
import 'package:ant_life/ui/world_map.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class MapFixture extends Friends {
  MapFixture()
    : super(
        Colony('Oak', Species.weaver, 17),
        server: Uri.parse('ws://localhost/friends'),
      );
  (String, int)? command;

  void show(Bond bond) {
    code = 'MEADOW';
    players = [
      PlayerPin(1, 'Oak', 0, Bond.self, game.supplies),
      PlayerPin(
        2,
        'Pine',
        1,
        bond,
        bond == Bond.friend ? game.supplies : null,
        species: Species.bull,
      ),
    ];
    notifyListeners();
  }

  @override
  void send(String action, int to) => command = (action, to);
}

void main() {
  for (final kind in [PointerDeviceKind.touch, PointerDeviceKind.mouse]) {
    testWidgets(
      'Open the online list and meet another species by ${kind.name}',
      (tester) async {
        final friends = MapFixture()..show(Bond.nearby);
        addTearDown(friends.dispose);
        bool? meet;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => OnlineButton(friends, () async {
                  meet = await Navigator.push<bool>(
                    context,
                    MaterialPageRoute(
                      builder: (_) => PlayerMap(friends, fromGame: true),
                    ),
                  );
                }),
              ),
            ),
          ),
        );
        Future<void> tap(String text) async {
          await tester.tap(find.text(text), kind: kind);
          await tester.pumpAndSettle();
        }

        await tap('2 online');
        expect(find.text('Oak (you)'), findsOneWidget);
        expect(find.text('Pine'), findsOneWidget);
        expect(find.text(Species.bull.title), findsOneWidget);
        await tap('Friend');
        expect(friends.command, ('request', 2));
        expect(find.text('Meet'), findsNothing);
        friends.game.capacity[0] = 1;
        friends.game.openMeetingRoom();
        friends.show(Bond.friend);
        await tester.pumpAndSettle();
        expect(find.textContaining('Team dig'), findsOneWidget);
        await tap('Send help');
        expect(friends.command, ('help', 2));
        await tap('Meet');
        expect(meet, isTrue);
        friends.leave();
        await tester.pumpAndSettle();
        expect(find.text('Players'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('Player map, request and help by ${kind.name}', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = kind == PointerDeviceKind.touch
          ? const Size(800, 1024)
          : const Size(1100, 640);
      addTearDown(tester.view.reset);
      final friends = MapFixture();
      addTearDown(friends.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: WorldMap(
            friends.game,
            friends: friends,
            onScout: (_) {},
            onVisit: (_) {},
          ),
        ),
      );
      Future<void> tap(String text) async {
        await tester.tap(find.text(text), kind: kind);
        await tester.pumpAndSettle();
      }

      await tap('Players');
      expect(find.text('Create room'), findsOneWidget);
      friends.show(Bond.nearby);
      await tester.pumpAndSettle();
      expect(find.text('Send help'), findsNothing);
      await tap('Pine');
      await tap('Friend');
      expect(friends.command, ('request', 2));
      friends.show(Bond.sent);
      await tester.pumpAndSettle();
      expect(find.text('Request sent'), findsOneWidget);
      friends.show(Bond.friend);
      await tester.pumpAndSettle();
      expect(find.text('Connected'), findsOneWidget);
      await tap('Send help');
      expect(friends.command, ('help', 2));
      await tap('Map');
      friends.show(Bond.incoming);
      await tester.pumpAndSettle();
      expect(find.textContaining('Can you friend me?'), findsOneWidget);
      await tap('Yes');
      expect(friends.command, ('yes', 2));
      await tap('No');
      expect(friends.command, ('no', 2));
      expect(tester.takeException(), isNull);
    });
  }
}

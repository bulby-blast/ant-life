import 'dart:io';

import 'package:ant_life/game/colony.dart';
import 'package:ant_life/game/friendship.dart';
import 'package:ant_life/game/nest.dart';
import 'package:ant_life/game/save.dart';
import 'package:ant_life/services/friends.dart';
import 'package:flutter_test/flutter_test.dart';

import '../tool/friends_server.dart';
import 'fixtures.dart';

Future<void> until(bool Function() ready) async {
  for (var i = 0; i < 300; i++) {
    if (ready()) return;
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
  fail('The players did not reach the expected state.');
}

void main() {
  late HttpServer server;
  late Friends one, two;
  PlayerPin other(Friends player) =>
      player.players.singleWhere((p) => p.bond != Bond.self);
  setUp(() async {
    server = await serveFriends(address: InternetAddress.loopbackIPv4, port: 0);
    final uri = Uri.parse('ws://127.0.0.1:${server.port}/friends');
    one = Friends(Colony('Home', Species.weaver, 15), server: uri);
    two = Friends(Colony('Hill', Species.bull, 10), server: uri);
    await one.join('Oak', '');
    await until(() => one.code != null);
  });
  tearDown(() async {
    one.dispose();
    two.dispose();
    await server.close(force: true);
  });

  Future<void> join() async {
    await two.join('Pine', one.code!);
    await until(() => one.players.length == 2 && two.players.length == 2);
    expect(other(one).name, 'Pine');
    expect(other(two).name, 'Oak');
    expect(
      other(one).slot,
      two.players.firstWhere((p) => p.bond == Bond.self).slot,
    );
  }

  test(
    'Online list separates private rooms and handles matching nicknames',
    () async {
      final three = Friends(
        Colony('Hill', Species.bull, 7),
        server: one.server,
      );
      addTearDown(three.dispose);
      await two.goOnline();
      await three.goOnline();
      await until(() => two.players.length == 2 && three.players.length == 2);
      expect(one.players.single.name, 'Oak');
      expect(two.players.map((p) => p.name).toSet(), {'Hill', 'Hill-2'});
      expect(other(two).supplies, isNull);
      two.send('request', one.players.single.id);
      three.leave();
      await until(() => two.players.length == 1);
      expect(one.request, isNull);
    },
  );

  test('Different species meet, dig together and keep only the room after unlinking', () async {
    one.leave();
    for (final player in [one, two]) {
      startInNest(player.game);
      player.game.autoLay = false;
      await player.goOnline();
    }
    await until(() => one.players.length == 2 && two.players.length == 2);
    expect(other(one).species, Species.bull);
    expect(other(two).species, Species.weaver);
    one.send('request', other(one).id);
    await until(() => two.request != null);
    expect(one.game.meetingRoom, isNull);
    two.send('yes', other(two).id);
    await until(
      () => one.game.meetingRoom != null && two.game.meetingRoom != null,
    );
    final room = one.game.meetingRoom!;
    expect(one.game.sites[room].parent, 0);
    expect(one.game.move([one.game.queen], one.game.center(room)), isTrue);
    one.game.advance(const Duration(seconds: 4));
    expect(one.game.atMeeting, isTrue);
    await until(() => two.game.visitors.isNotEmpty);
    expect(two.game.visitors.values.single, (
      name: 'Home',
      species: Species.weaver,
    ));
    final loaded = decodeColony(encodeColony(one.game));
    loaded.openMeetingRoom();
    expect(loaded.meetingRoom, room);
    expect(loaded.sites.length, one.game.sites.length);
    expect(loaded.visitors, isEmpty);

    void dig(Colony game) {
      for (var i = 0; i < teamScoops; i++) {
        game.digStep(game.queen, heading: 0, down: true);
        game.advance(const Duration(seconds: 1));
      }
    }

    dig(two.game);
    await until(
      () => other(two).mine == teamScoops && other(one).theirs == teamScoops,
    );
    expect(one.game.food, 3);
    dig(one.game);
    await until(
      () =>
          one.game.food == 5 &&
          two.game.food == 5 &&
          other(one).mine == 0 &&
          other(two).mine == 0,
    );
    for (final player in [one, two]) {
      expect(player.game.water, 5);
      expect(player.notice, contains('Team dig'));
    }
    two.send('unlink', other(two).id);
    await until(
      () => other(two).bond != Bond.friend && other(one).bond != Bond.friend,
    );
    expect(two.game.visitors, isEmpty);
    expect(one.game.meetingRoom, room);
    expect(other(one).supplies, isNull);
  });

  test(
    'Two players agree on invitations, tunnels, live counts and deliveries',
    () async {
      await join();
      final pine = other(one).id;
      final oak = other(two).id;
      expect(other(two).supplies, isNull);
      one.send('help', pine);
      one.send('request', pine);
      one.send('yes', pine);
      one.send('request', pine);
      await until(() => two.request != null && other(one).bond == Bond.sent);
      expect(two.request!.name, 'Oak');
      expect(two.game.food, 3);
      expect(two.game.water, 3);
      two.send('yes', oak);
      await until(
        () => other(one).bond == Bond.friend && other(two).bond == Bond.friend,
      );
      expect(one.request, isNull);
      expect(two.request, isNull);
      one.send('help', pine);
      one.send('help', pine);
      two.send('help', oak);
      await until(
        () =>
            one.wait > 0 &&
            two.wait > 0 &&
            other(one).supplies?.food == 5 &&
            other(two).supplies?.water == 5,
      );
      for (final player in [one, two]) {
        expect(player.game.supplies, (ants: 1, food: 5, water: 5));
        expect(decodeColony(encodeColony(player.game)).food, 5);
      }
      two.game.ants.add(Ant(1, -1));
      await until(() => other(one).supplies?.ants == 2);
      expect(one.game.ants.length, 1);
      one.send('unlink', pine);
      await until(
        () => other(two).bond != Bond.friend && other(one).bond != Bond.friend,
      );
      expect(other(two).supplies, isNull);
      one.leave();
      await until(() => two.players.length == 1);
    },
  );

  test('Meet becomes available after digging while already linked', () async {
    await join();
    one.send('request', other(one).id);
    await until(() => two.request != null);
    two.send('yes', other(two).id);
    await until(() => other(one).bond == Bond.friend);
    expect(one.game.meetingRoom, isNull);
    var ready = false;
    one.addListener(() => ready = one.game.meetingRoom != null);
    one.game.dig(one.game.queen, 0);
    one.game.advance(const Duration(seconds: 7));
    await until(() => ready);
    expect(one.game.meetingRoom, isNotNull);
    expect(two.game.meetingRoom, isNull);
  });

  test(
    'No blocks repeat requests and a new connection inherits no links',
    () async {
      await join();
      final oldId = other(one).id;
      one.send('request', oldId);
      await until(() => two.request != null);
      two.send('no', other(two).id);
      await until(() => other(one).bond == Bond.declined);
      one.send('request', oldId);
      one.send('help', oldId);
      two.send('request', other(two).id);
      await until(() => one.request != null);
      expect(two.request, isNull);
      expect(two.game.food, 3);
      two.leave();
      await until(() => one.request == null && one.players.length == 1);
      await join();
      expect(other(one).id, isNot(oldId));
      expect(other(one).bond, Bond.nearby);
    },
  );

  test('Room codes and unique nicknames keep separate games apart', () async {
    await two.join('oak', one.code!);
    await until(() => two.error != null);
    expect(two.error, contains('taken'));
    await two.join('Pine', '000000');
    await until(() => two.error != null);
    expect(two.error, contains('code'));
    await two.join('Pine', '');
    await until(() => two.code != null);
    expect(two.code, isNot(one.code));
    expect(two.players, hasLength(1));
    expect(one.players, hasLength(1));
  });
}

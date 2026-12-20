import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:ant_life/game/friendship.dart';
import 'package:ant_life/game/nest.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf;
import 'package:shelf_static/shelf_static.dart';
import 'package:shelf_web_socket/shelf_web_socket.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

class _Player {
  _Player(this.id, this.name, this.slot, this.socket, this.species);

  final int id, slot;
  final String name;
  final WebSocketChannel socket;
  final Species species;
  bool visiting = false;
  final work = <int, int>{};
  final bonds = <int, Bond>{};
  Supplies counts = (ants: 1, food: 0, water: 0);
  final cooldown = Stopwatch();

  Bond bond(_Player other) =>
      other == this ? Bond.self : bonds[other.id] ?? Bond.nearby;

  void send(Map<String, Object> event) => socket.sink.add(jsonEncode(event));

  void showMap(String code, Iterable<_Player> players) {
    send({
      'room': code,
      'players': [
        for (final p in players)
          PlayerPin(
            p.id,
            p.name,
            p.slot,
            bond(p),
            p == this || bond(p) == Bond.friend ? p.counts : null,
            species: p.species,
            visiting: p.visiting,
            mine: work[p.id] ?? 0,
            theirs: p.work[id] ?? 0,
          ),
      ],
    });
  }
}

/// A connection owns one player. Commands identify only the other player.
class FriendRooms {
  final _rooms = <String, List<_Player>>{};
  final _random = Random.secure();
  int _nextId = 1;

  String _makeCode() {
    const letters = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    String code;
    do {
      code = List.generate(
        6,
        (_) => letters[_random.nextInt(letters.length)],
      ).join();
    } while (_rooms.containsKey(code));
    return code;
  }

  void connect(WebSocketChannel socket, String? protocol) {
    _Player? joined;
    var rejected = false;
    var code = '';
    final timeout = Timer(
      const Duration(seconds: 12),
      () => socket.sink.close(),
    );
    void reject(String error) {
      rejected = true;
      socket.sink.add(jsonEncode({'error': error}));
      socket.sink.close();
    }

    void refresh() {
      final players = _rooms[code]!;
      for (final player in players) {
        player.showMap(code, players);
      }
    }

    void leave() {
      timeout.cancel();
      final player = joined;
      if (player == null) return;
      joined = null;
      final players = _rooms[code]!..remove(player);
      for (final other in players) {
        other.bonds.remove(player.id);
        other.work.remove(player.id);
      }
      if (players.isEmpty) {
        _rooms.remove(code);
      } else {
        refresh();
      }
    }

    socket.stream.listen(
      (Object? raw) {
        if (rejected || raw is! String || raw.length > 512) return;
        final Object? event;
        try {
          event = jsonDecode(raw);
        } on FormatException {
          return;
        }
        if (event is! Map<String, dynamic>) return;
        final player = joined;
        if (player == null) {
          final nickname = event['name'];
          final room = event['join'];
          if (nickname is! String ||
              !nicknamePattern.hasMatch(nickname) ||
              room is! String) {
            return reject('Choose a nickname with letters or numbers.');
          }
          code = room.isEmpty ? _makeCode() : room;
          if (room.isEmpty || code == lobby) _rooms[code] ??= [];
          final players = _rooms[code];
          if (players == null) {
            return reject('Check the room code and try again.');
          }
          if (code != lobby && players.length >= roomSize) {
            return reject('This room is full.');
          }
          var name = nickname;
          final names = players.map((p) => p.name.toLowerCase()).toSet();
          for (var i = 2; names.contains(name.toLowerCase()); i++) {
            if (code != lobby) {
              return reject('That nickname is taken. Pick another one.');
            }
            final suffix = '-$i';
            name =
                nickname.substring(
                  0,
                  min(nickname.length, 16 - suffix.length),
                ) +
                suffix;
          }
          final type = event['species'];
          final species =
              Species.values.where((s) => s.name == type).firstOrNull ??
              Species.weaver;
          var slot = 0;
          while (players.any((p) => p.slot == slot)) {
            slot++;
          }
          timeout.cancel();
          final me = _Player(_nextId++, name, slot, socket, species);
          joined = me;
          players.add(me);
          refresh();
          return;
        }

        if (event case {
          'ants': final int ants,
          'food': final int food,
          'water': final int water,
        }) {
          if ([ants, food, water].any((n) => n < 0 || n > 999999)) return;
          final counts = (ants: ants, food: food, water: water);
          final visiting = event['visiting'] == true;
          if (counts != player.counts || visiting != player.visiting) {
            player.counts = counts;
            player.visiting = visiting;
            refresh();
          }
          return;
        }
        final target = event['to'];
        final other = _rooms[code]!.where((p) => p.id == target).firstOrNull;
        if (other == null || other == player) return;
        final bond = player.bond(other);
        void link(Bond mine, Bond theirs) {
          player.work.remove(other.id);
          other.work.remove(player.id);
          player.bonds[other.id] = mine;
          other.bonds[player.id] = theirs;
          refresh();
        }

        switch (event['action']) {
          case 'request' when bond == Bond.nearby:
            link(Bond.sent, Bond.incoming);
          case 'yes' when bond == Bond.incoming:
            link(Bond.friend, Bond.friend);
            other.send({
              'notice': '${player.name} said yes! Your colonies are connected.',
            });
          case 'no' when bond == Bond.incoming:
            link(Bond.nearby, Bond.declined);
          case 'unlink' when bond == Bond.friend:
            link(Bond.nearby, Bond.declined);
          case 'dig' when bond == Bond.friend:
            final amount = event['scoops'];
            if (amount is! int || amount < 1 || amount > teamScoops) return;
            final before = player.work[other.id] ?? 0;
            if (before == teamScoops) return;
            player.work[other.id] = min(teamScoops, before + amount);
            if (player.work[other.id] == teamScoops &&
                other.work[player.id] == teamScoops) {
              player.work.remove(other.id);
              other.work.remove(player.id);
              player.send({'harvest': other.name});
              other.send({'harvest': player.name});
            }
            refresh();
          case 'help' when bond == Bond.friend:
            if (player.cooldown.isRunning &&
                player.cooldown.elapsed.inSeconds < helpSeconds) {
              return;
            }
            player.cooldown
              ..reset()
              ..start();
            other.send({'delivery': player.name});
            player.send({'sent': other.name});
        }
      },
      onError: (Object _) => leave(),
      onDone: leave,
      cancelOnError: true,
    );
  }
}

Future<HttpServer> serveFriends({
  required InternetAddress address,
  required int port,
  String? webRoot,
  String? allowedOrigin,
}) {
  final rooms = FriendRooms();
  final socket = webSocketHandler(
    rooms.connect,
    pingInterval: const Duration(seconds: 15),
  );
  final files = webRoot == null
      ? null
      : createStaticHandler(webRoot, defaultDocument: 'index.html');
  return shelf.serve(
    (request) {
      if (request.url.path != 'friends') {
        return files?.call(request) ??
            Response.notFound('Open the game on its web server.');
      }
      final origin = request.headers['origin'];
      const localGames = {'http://127.0.0.1:8731', 'http://127.0.0.1:8732'};
      if (origin != null &&
          origin != request.requestedUri.origin &&
          origin != allowedOrigin &&
          !(address.isLoopback && localGames.contains(origin))) {
        return Response.forbidden('Open the game on the same server.');
      }
      return socket(request);
    },
    address,
    port,
  );
}

Future<void> main(List<String> args) async {
  final lan = args.contains('--lan');
  final root = File('build/web/index.html').existsSync() ? 'build/web' : null;
  final server = await serveFriends(
    address: lan ? InternetAddress.anyIPv4 : InternetAddress.loopbackIPv4,
    port: int.parse(Platform.environment['PORT'] ?? (lan ? '8734' : '8733')),
    webRoot: root,
    allowedOrigin: Platform.environment['ANT_ORIGIN'],
  );
  if (root == null) {
    stdout.writeln(
      'Only the room server is running. Build the web game and restart to serve both.',
    );
  } else {
    stdout.writeln(
      'Open http://127.0.0.1:${server.port}/ and start playing. Tap the online count to see players.',
    );
    if (lan) {
      for (final network in await NetworkInterface.list(
        type: InternetAddressType.IPv4,
      )) {
        for (final address in network.addresses) {
          stdout.writeln(
            'On the same network open http://${address.address}:${server.port}/',
          );
        }
      }
    }
  }
}

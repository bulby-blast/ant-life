import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../game/colony.dart';
import '../game/friendship.dart';

Uri? get friendServer {
  const endpoint = String.fromEnvironment('ANT_SERVER');
  if (endpoint.isNotEmpty) return Uri.parse(endpoint);
  if (!kIsWeb || Uri.base.host.endsWith('.github.io')) return null;
  if (Uri.base.host == '127.0.0.1' &&
      (Uri.base.port == 8731 || Uri.base.port == 8732)) {
    return Uri.parse('ws://127.0.0.1:8733/friends');
  }
  return Uri.base
      .resolve('/friends')
      .replace(scheme: Uri.base.scheme == 'https' ? 'wss' : 'ws');
}

/// Lives for one game. Closing the map keeps the connection open.
class Friends extends ChangeNotifier {
  Friends(this.game, {Uri? server, this.onDelivery})
    : server = server ?? friendServer;

  final Colony game;
  final Uri? server;
  final VoidCallback? onDelivery;
  WebSocketChannel? _socket;
  Timer? _timeout, _pulse;
  Supplies? _last;
  bool _visiting = false;
  final _lastScoop = <int, int>{};
  bool get inLobby => code == lobby;

  Future<void> goOnline([String? nickname]) async {
    if (server == null) return;
    final name = game.name.trim();
    await join(
      nickname ?? (nicknamePattern.hasMatch(name) ? name : 'Explorer'),
      lobby,
    );
  }

  String? code, error;
  String notice = '';
  int wait = 0;
  Timer? _helpTimer;
  List<PlayerPin> players = [];
  PlayerPin? get request =>
      players.where((p) => p.bond == Bond.incoming).firstOrNull;
  bool get connecting => _socket != null && code == null;

  Future<void> join(String nickname, String room) async {
    if (_socket != null || server == null) return;
    error = null;
    final name = nickname.trim();
    if (!nicknamePattern.hasMatch(name)) {
      error = 'Start with a letter or number. Use up to 16 letters, numbers, spaces, - or _.';
      notifyListeners();
      return;
    }
    const failed =
        'Could not join. Open the game from the room server and try again.';
    final socket = WebSocketChannel.connect(server!);
    _socket = socket;
    _timeout = Timer(const Duration(seconds: 10), () => leave(failed));
    notifyListeners();
    void disconnected() {
      if (_socket == socket) {
        leave(
          code == null ? failed : 'Disconnected. Join again to play together.',
        );
      }
    }

    socket.stream.listen(
      (Object? data) {
        if (_socket != socket || data is! String) return;
        try {
          _read(jsonDecode(data) as Map<String, dynamic>);
        } catch (_) {
          leave('Could not read this room. Check the game version.');
        }
      },
      onDone: disconnected,
      onError: (Object _) => disconnected(),
    );
    try {
      await socket.ready;
      if (_socket == socket) {
        socket.sink.add(
          jsonEncode({
            'join': room.trim().toUpperCase(),
            'name': name,
            'species': game.species.name,
          }),
        );
      }
    } catch (_) {
      disconnected();
    }
  }

  void _read(Map<String, dynamic> event) {
    if (event['error'] case final String message) {
      leave(message);
      return;
    }
    if (event['room'] case final String room) {
      final lastFriends = players
          .where((p) => p.bond == Bond.friend)
          .map((p) => p.id)
          .toSet();
      _timeout?.cancel();
      code = room;
      players = (event['players'] as List<dynamic>)
          .map((p) => PlayerPin.fromJson(p as Map<String, dynamic>))
          .toList();
      final linked = players.where((p) => p.bond == Bond.friend);
      _lastScoop.removeWhere((id, _) => !linked.any((p) => p.id == id));
      game.visitors.clear();
      for (final p in linked) {
        _lastScoop.putIfAbsent(p.id, () => game.scoops);
        if (p.visiting) {
          game.visitors[p.id] = (name: p.name, species: p.species);
        }
      }
      if (linked.length < lastFriends.length) {
        notice = 'A colony disconnected.';
      } else if (linked.length > lastFriends.length) {
        final newFriend = linked.firstWhere((p) => !lastFriends.contains(p.id));
        notice =
            'Connected to ${newFriend.name}! Choose their name to send help.';
        game.say(notice);
      }
      _shareCounts();
      _pulse ??= Timer.periodic(const Duration(seconds: 1), (_) {
        final previousRoom = game.meetingRoom;
        _shareCounts();
        if (game.meetingRoom != previousRoom) notifyListeners();
      });
    } else if (event['harvest'] case final String name) {
      game.receiveHelp(name);
      notice = 'Team dig with $name! Both nests earned 2 food and 2 water.';
      game.say(notice);
      _shareCounts();
      onDelivery?.call();
    } else if (event['delivery'] case final String name) {
      game.receiveHelp(name);
      notice = game.message;
      _shareCounts();
      onDelivery?.call();
    } else if (event['sent'] case final String name) {
      notice = 'Sent 2 food and 2 water to $name!';
      wait = helpSeconds;
      _helpTimer?.cancel();
      _helpTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
        wait = (helpSeconds - timer.tick).clamp(0, helpSeconds);
        if (wait == 0) timer.cancel();
        notifyListeners();
      });
      game.say(notice);
    } else if (event['notice'] case final String message) {
      notice = message;
      game.say(notice);
    }
    notifyListeners();
  }

  void _shareCounts() {
    if (_lastScoop.isNotEmpty) {
      game.openMeetingRoom();
      for (final id in _lastScoop.keys) {
        final amount = game.scoops - _lastScoop[id]!;
        if (amount <= 0) continue;
        _lastScoop[id] = game.scoops;
        _socket!.sink.add(
          jsonEncode({
            'action': 'dig',
            'to': id,
            'scoops': amount.clamp(1, teamScoops),
          }),
        );
      }
    }
    final current = game.supplies;
    final visiting = _lastScoop.isNotEmpty && game.atMeeting;
    if (_last == current && _visiting == visiting) return;
    _last = current;
    _visiting = visiting;
    _socket?.sink.add(
      jsonEncode({
        'ants': current.ants,
        'visiting': visiting,
        'food': current.food,
        'water': current.water,
      }),
    );
  }

  void send(String action, int to) {
    if (code == null) return;
    notice = '';
    _socket!.sink.add(jsonEncode({'action': action, 'to': to}));
  }

  void leave([String? message]) {
    _disconnect();
    error = message;
    if (message != null) game.say(message);
    notifyListeners();
  }

  void _disconnect() {
    final socket = _socket;
    _socket = null;
    _timeout?.cancel();
    _pulse?.cancel();
    _helpTimer?.cancel();
    _pulse = null;
    _last = null;
    _lastScoop.clear();
    game.visitors.clear();
    _visiting = false;
    code = null;
    players = [];
    wait = 0;
    notice = '';
    socket?.sink.close();
  }

  @override
  void dispose() {
    _disconnect();
    super.dispose();
  }
}

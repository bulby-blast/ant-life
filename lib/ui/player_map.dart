import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../art/camera.dart';
import '../art/meadow.dart';
import '../art/mesh.dart';
import '../game/colony.dart';
import '../game/friendship.dart';
import '../game/nest.dart';
import '../services/friends.dart';
import 'controls.dart';

class OnlineButton extends StatelessWidget {
  const OnlineButton(this.friends, this.onTap, {super.key});
  final Friends friends;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: friends,
    builder: (_, _) => GameButton(
      friends.connecting
          ? 'Joining…'
          : friends.code == null
          ? 'Players'
          : '${friends.players.length} online',
      onTap,
      hint: 'Online players',
      icon: Icons.groups_rounded,
      primary: friends.request != null,
      height: 32,
      width: 101,
    ),
  );
}

class FriendRequest extends StatelessWidget {
  const FriendRequest(this.friends, {super.key});
  final Friends friends;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: friends,
    builder: (_, _) {
      final from = friends.request;
      if (from == null) return const SizedBox.shrink();
      return Center(
        heightFactor: 1,
        child: Container(
          constraints: const BoxConstraints(maxWidth: 520),
          decoration: panel(radius: 18),
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  '${from.name} asks\nCan you friend me?',
                  style: label(17),
                ),
              ),
              GameButton(
                'Yes',
                () => friends.send('yes', from.id),
                primary: true,
                width: 76,
                height: 46,
              ),
              const SizedBox(width: 6),
              GameButton(
                'No',
                () => friends.send('no', from.id),
                width: 66,
                height: 46,
              ),
            ],
          ),
        ),
      );
    },
  );
}

class PlayerMap extends StatefulWidget {
  const PlayerMap(this.friends, {this.fromGame = false, super.key});
  final bool fromGame;
  final Friends friends;

  @override
  State<PlayerMap> createState() => _PlayerMapState();
}

class _PlayerMapState extends State<PlayerMap> {
  Friends get friends => widget.friends;
  late final name = TextEditingController(text: friends.game.name);
  final room = TextEditingController();
  int? selected;
  late bool listing = widget.fromGame || friends.inLobby;

  @override
  void dispose() {
    name.dispose();
    room.dispose();
    super.dispose();
  }

  Widget _join() => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 460),
        decoration: panel(),
        padding: const EdgeInsets.all(22),
        child: Column(
          children: [
            const Icon(Icons.groups_rounded, color: gold, size: 54),
            Text('Play together', style: label(28)),
            const SizedBox(height: 12),
            if (friends.server == null)
              Text(
                'Open the game from an Ant Life room server to play together. On the same Wi-Fi, use the link shown on the computer hosting the room.',
                style: label(18, mint),
              )
            else ...[
              Text(
                'Use a nickname. Go online with players on this server or share a private room code with friends. Up to $roomSize players can join a private room.',
                style: label(16, mint),
                textAlign: TextAlign.center,
              ),
              TextField(
                controller: name,
                maxLength: 16,
                style: label(19),
                decoration: const InputDecoration(
                  labelText: 'Nickname',
                  counterText: '',
                ),
              ),
              const SizedBox(height: 16),
              GameButton(
                'Go online',
                friends.connecting
                    ? null
                    : () {
                        listing = true;
                        friends.goOnline(name.text);
                      },
                primary: true,
                icon: Icons.groups_rounded,
              ),
              const SizedBox(height: 12),
              GameButton(
                'Create room',
                friends.connecting ? null : () => friends.join(name.text, ''),
                primary: true,
                icon: Icons.add_rounded,
              ),
              const SizedBox(height: 15),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: room,
                      maxLength: 6,
                      style: label(20, gold),
                      textCapitalization: TextCapitalization.characters,
                      autocorrect: false,
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(
                        labelText: 'Room code',
                        counterText: '',
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  GameButton(
                    'Join',
                    friends.connecting || room.text.trim().length != 6
                        ? null
                        : () => friends.join(name.text, room.text),
                    width: 112,
                  ),
                ],
              ),
              if (friends.connecting || friends.error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: Text(
                    friends.error ?? 'Connecting…',
                    style: label(16, gold),
                  ),
                ),
            ],
          ],
        ),
      ),
    ),
  );

  String _supplies(Supplies counts) =>
      "${counts.ants} ${counts.ants == 1 ? 'ant' : 'ants'}  •  ${counts.food} food  •  ${counts.water} water";

  Widget _list() => ListView(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    children: [
      if (friends.notice.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            friends.notice,
            style: label(15, gold),
            textAlign: TextAlign.center,
          ),
        ),
      for (final pin in friends.players)
        Center(
          child: Container(
            constraints: const BoxConstraints(maxWidth: 660),
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(12),
            decoration: panel(radius: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      pin.bond == Bond.friend
                          ? Icons.handshake_rounded
                          : Icons.pest_control_rounded,
                      color: pin.bond == Bond.self ? gold : mint,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            pin.bond == Bond.self
                                ? '${pin.name} (you)'
                                : pin.name,
                            style: label(17),
                          ),
                          Text(pin.species.title, style: label(13, mint)),
                        ],
                      ),
                    ),
                    if (pin.bond == Bond.nearby)
                      GameButton(
                        'Friend',
                        () => friends.send('request', pin.id),
                        primary: true,
                        icon: Icons.person_add_rounded,
                        width: 106,
                        height: 39,
                      )
                    else
                      Text(switch (pin.bond) {
                        Bond.sent => 'Request sent',
                        Bond.incoming => 'Wants to connect',
                        Bond.declined => 'Declined',
                        Bond.friend => 'Connected',
                        _ => 'Online',
                      }, style: label(14, gold)),
                  ],
                ),
                if (pin.bond == Bond.friend) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Team dig   You ${pin.mine}/$teamScoops   •   ${pin.name} ${pin.theirs}/$teamScoops',
                    style: label(15, gold),
                  ),
                  Text(
                    'Dig $teamScoops scoops each. Both nests get 2 food and 2 water.',
                    style: label(14),
                  ),
                  if (pin.supplies case final counts?)
                    Text(_supplies(counts), style: label(14, mint)),
                  if (pin.visiting)
                    Text(
                      '${pin.name} is in the meeting chamber!',
                      style: label(14, gold),
                    ),
                  if (friends.game.meetingRoom == null)
                    Text(
                      'Dig your first chamber to open the meeting tunnel.',
                      style: label(14),
                    ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (widget.fromGame && friends.game.meetingRoom != null)
                        GameButton(
                          'Meet',
                          () => Navigator.pop(context, true),
                          width: 80,
                          height: 38,
                          primary: true,
                        ),
                      GameButton(
                        friends.wait == 0
                            ? 'Send help'
                            : 'Wait ${friends.wait}s',
                        friends.wait == 0
                            ? () => friends.send('help', pin.id)
                            : null,
                        width: 113,
                        height: 38,
                      ),
                      GameButton(
                        'Unlink',
                        () => friends.send('unlink', pin.id),
                        width: 85,
                        height: 38,
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
    ],
  );

  Widget _actions(PlayerPin? pin) {
    final counts = pin?.supplies;
    final text = switch (pin?.bond) {
      null when friends.players.length == 1 && friends.inLobby =>
        'Waiting for other players on this server.',
      null =>
        friends.players.length == 1
            ? 'Give a friend the room code above.'
            : 'Choose a player’s name.',
      Bond.nearby => 'Ask ${pin!.name} to connect colonies?',
      Bond.sent => 'Waiting for ${pin!.name} to answer…',
      Bond.declined => '${pin!.name} declined the request.',
      Bond.incoming => 'Answer the friend request above.',
      _ => '${pin!.name}  •  ${_supplies(counts!)}',
    };
    return Container(
      decoration: panel(radius: 18),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (friends.notice.isNotEmpty)
            Text(
              friends.notice,
              style: label(16, gold),
              textAlign: TextAlign.center,
            ),
          Wrap(
            spacing: 12,
            runSpacing: 6,
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(text, style: label(17), textAlign: TextAlign.center),
              if (pin != null && pin.bond == Bond.nearby)
                GameButton(
                  'Friend',
                  () => friends.send('request', pin.id),
                  primary: true,
                  width: 132,
                  height: 46,
                  icon: Icons.person_add_rounded,
                ),
              if (pin != null && pin.bond == Bond.friend) ...[
                GameButton(
                  friends.wait == 0 ? 'Send help' : 'Wait ${friends.wait}s',
                  friends.wait == 0 ? () => friends.send('help', pin.id) : null,
                  primary: true,
                  icon: Icons.volunteer_activism_rounded,
                  width: 156,
                  height: 46,
                ),
                GameButton(
                  'Unlink',
                  () => friends.send('unlink', pin.id),
                  width: 92,
                  height: 46,
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _meadow() {
    final players = friends.players;
    final me = players.firstWhere((p) => p.bond == Bond.self);
    final pin = players.where((p) => p.id == selected).firstOrNull;
    return Column(
      children: [
        Expanded(
          child: LayoutBuilder(
            builder: (_, box) {
              final wide = box.maxWidth >= 600;
              final width = max(box.maxWidth, 310.0);
              final columns = wide ? 3 : 2;
              const slots = [0, 5, 2, 3, 1, 4];
              final last = players.map((p) => p.slot).reduce(max);
              final rows = max(roomSize, last + 1) / columns;
              final height = max(box.maxHeight, rows.ceil() * 122.0);
              Offset at(PlayerPin p) {
                // Put the first two nests across the clearing from each other.
                final i = p.slot < slots.length ? slots[p.slot] : p.slot;
                return Offset(
                  width * ((i % columns) + .5) / columns,
                  height * ((i ~/ columns) + .5) / rows.ceil(),
                );
              }

              final radius = min(92.0, width / (wide ? 6 : 4) - 5);
              return SingleChildScrollView(
                child: SizedBox(
                  width: width,
                  height: height,
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: RepaintBoundary(
                          child: CustomPaint(
                            painter: _RoomMeadow(friends.game, friends.code!),
                          ),
                        ),
                      ),
                      CustomPaint(
                        size: Size(width, height),
                        painter: _Trails(at(me), [
                          for (final p in players)
                            if (p.bond == Bond.friend) at(p),
                        ], players.map(at).toList()),
                      ),
                      for (final p in players)
                        Positioned(
                          left: at(p).dx - radius,
                          top: at(p).dy - 54,
                          width: radius * 2,
                          child: Column(
                            children: [
                              Icon(
                                p == me
                                    ? Icons.home_rounded
                                    : p.bond == Bond.friend
                                    ? Icons.handshake_rounded
                                    : Icons.location_on_rounded,
                                size: 42,
                                color: p == me ? gold : cream,
                              ),
                              GameButton(
                                p == me ? '${p.name} (you)' : p.name,
                                () => setState(() => selected = p.id),
                                primary: p == pin,
                                height: 46,
                              ),
                              Text(
                                switch (p.bond) {
                                  Bond.friend => 'Connected',
                                  Bond.self => 'Your colony',
                                  Bond.sent => 'Request sent',
                                  Bond.incoming => 'Wants to connect',
                                  _ => 'Online',
                                },
                                style: label(
                                  14,
                                  p.bond == Bond.friend ? gold : mint,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        Padding(padding: const EdgeInsets.all(10), child: _actions(pin)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(
          'assets/forest.png',
          fit: BoxFit.cover,
          color: const Color(0xbc06231e),
          colorBlendMode: BlendMode.srcOver,
        ),
        SafeArea(
          child: ListenableBuilder(
            listenable: friends,
            builder: (_, _) => Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      GameButton(
                        widget.fromGame ? 'Back' : 'Map',
                        () => Navigator.pop(context),
                        width: 98,
                        height: 46,
                        icon: Icons.arrow_back_rounded,
                      ),
                      Expanded(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            friends.code == null
                                ? 'Players'
                                : friends.inLobby
                                ? '${friends.players.length} online'
                                : 'Room  ${friends.code}',
                            style: label(25, gold),
                          ),
                        ),
                      ),
                      if (friends.code != null)
                        GameButton(
                          friends.inLobby ? 'Go offline' : 'Leave room',
                          () {
                            friends.leave();
                            selected = null;
                          },
                          width: 132,
                          height: 46,
                        ),
                    ],
                  ),
                ),
                if (friends.code != null)
                  Wrap(
                    spacing: 10,
                    children: [
                      GameButton(
                        listing ? 'Nest map' : 'Player list',
                        () => setState(() => listing = !listing),
                        height: 36,
                        width: 110,
                      ),
                      if (friends.inLobby)
                        GameButton(
                          'Private room',
                          () {
                            friends.leave();
                            listing = false;
                            selected = null;
                          },
                          height: 36,
                          width: 128,
                        ),
                    ],
                  ),
                Expanded(
                  child: friends.code == null
                      ? _join()
                      : listing
                      ? _list()
                      : _meadow(),
                ),
              ],
            ),
          ),
        ),
        SafeArea(
          child: Align(
            alignment: const Alignment(0, -.58),
            child: FriendRequest(friends),
          ),
        ),
      ],
    ),
  );
}

class _RoomMeadow extends CustomPainter {
  _RoomMeadow(this.game, this.code);
  final Colony game;
  final String code;

  @override
  void paint(Canvas canvas, Size size) {
    final camera = Camera(size, surface, 0, pi / 2, 1150);
    final mesh = Mesh(camera);
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    Meadow(mesh, game).terrain(canvas, int.parse(code, radix: 36));
    mesh.flush(canvas);
    canvas.drawColor(const Color(0x7205231a), BlendMode.srcOver);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_RoomMeadow old) => old.code != code;
}

class _Trails extends CustomPainter {
  _Trails(this.home, this.friends, this.hills);
  final List<Offset> hills;
  final Offset home;
  final List<Offset> friends;

  @override
  void paint(Canvas canvas, Size size) {
    final brush = Paint()..strokeCap = StrokeCap.round;
    for (final other in friends) {
      canvas.drawLine(
        home,
        other,
        brush
          ..color = ink
          ..strokeWidth = 19,
      );
      canvas.drawLine(
        home,
        other,
        brush
          ..color = mint
          ..strokeWidth = 11,
      );
      final steps = (other - home).distance ~/ 22;
      for (var i = 1; i < steps; i++) {
        canvas.drawCircle(
          Offset.lerp(home, other, i / steps)!,
          3,
          brush..color = spruce,
        );
      }
    }
    for (final hill in hills) {
      final center = hill - const Offset(0, 32);
      canvas.drawOval(
        Rect.fromCenter(center: center, width: 100, height: 64),
        brush..color = const Color(0xff82421e),
      );
      for (var i = 0; i < 18; i++) {
        final a = i * pi / 9;
        canvas.drawCircle(
          center + Offset(43 * cos(a), 27 * sin(a)),
          7 + i % 3.0,
          brush
            ..color = i.isEven
                ? const Color(0xffbd7336)
                : const Color(0xffdc9745),
        );
      }
      canvas.drawCircle(center, 22, brush..color = const Color(0xff381d16));
    }
  }

  @override
  bool shouldRepaint(_Trails old) => true;
}

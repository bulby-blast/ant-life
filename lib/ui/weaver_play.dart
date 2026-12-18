import 'dart:async';
import 'dart:math';

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../art/action_picture.dart';
import '../art/weaver_scene.dart';
import '../game/weaver.dart';
import '../services/device.dart';
import 'controls.dart';

class WeaverPlay extends StatefulWidget {
  const WeaverPlay({required this.nest, required this.device, super.key});
  final WeaverNest nest;
  final Device device;

  @override
  State<WeaverPlay> createState() => _WeaverPlayState();
}

class _WeaverPlayState extends State<WeaverPlay>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  WeaverNest get game => widget.nest;
  late final Ticker ticker;
  Duration? previous;
  int lastSave = 0;
  bool paused = false;
  bool inactive = false;
  bool zoomOut = false;
  Offset stick = Offset.zero;
  final keys = <LogicalKeyboardKey>{};
  static final directions = {
    LogicalKeyboardKey.arrowLeft: Direction.left,
    LogicalKeyboardKey.keyA: Direction.left,
    LogicalKeyboardKey.arrowRight: Direction.right,
    LogicalKeyboardKey.keyD: Direction.right,
    LogicalKeyboardKey.arrowUp: Direction.up,
    LogicalKeyboardKey.keyW: Direction.up,
    LogicalKeyboardKey.arrowDown: Direction.down,
    LogicalKeyboardKey.keyS: Direction.down,
  };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    lastSave = game.tick;
    ticker = createTicker(frame)..start();
  }

  void save() {
    lastSave = game.tick;
    unawaited(widget.device.saveWeaver(game));
  }

  void stop() {
    keys.clear();
    stick = Offset.zero;
    previous = null;
    save();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    inactive = state != AppLifecycleState.resumed;
    if (inactive) stop();
  }

  @override
  void dispose() {
    save();
    WidgetsBinding.instance.removeObserver(this);
    ticker.dispose();
    super.dispose();
  }

  Direction? get move {
    if (stick.distance < .18) return directions[keys.lastOrNull];
    if (stick.dx.abs() > stick.dy.abs()) {
      return stick.dx > 0 ? Direction.right : Direction.left;
    }
    return stick.dy > 0 ? Direction.down : Direction.up;
  }

  void frame(Duration now) {
    if (paused || inactive) return;
    final delta = now - (previous ?? now);
    previous = now;
    final tick = game.tick;
    final workers = game.workers.length;
    game.advance(delta, move: move);
    if (tick == game.tick) return;
    if (game.workers.length > workers) {
      unawaited(widget.device.play('hatch'));
    } else if (game.bursts.any((b) => b.born > tick)) {
      unawaited(widget.device.play('dig'));
    }
    if (game.tick - lastSave >= 5 * WeaverNest.hz) save();
    setState(() {});
  }

  void dig({bool down = false}) {
    game.dig(down: down);
    unawaited(widget.device.play('dig'));
  }

  void shoot() {
    game.shoot();
    unawaited(widget.device.play('hit'));
  }

  void lay() {
    game.lay();
    unawaited(widget.device.play('lay'));
  }

  KeyEventResult key(FocusNode node, KeyEvent event) {
    final key = event.logicalKey;
    if (event is KeyUpEvent) {
      keys.remove(key);
    } else if (event is KeyDownEvent && !paused) {
      if (key == LogicalKeyboardKey.arrowDown &&
          HardwareKeyboard.instance.isShiftPressed) {
        if (!event.synthesized) dig(down: true);
      } else if (directions[key] case final direction?) {
        keys.add(key);
        game.steer(direction);
      } else if (key == LogicalKeyboardKey.space) {
        dig();
      } else if (key == LogicalKeyboardKey.keyF) {
        shoot();
      } else if (key == LogicalKeyboardKey.keyE) {
        lay();
      } else if (key == LogicalKeyboardKey.escape) {
        unawaited(pause());
      } else {
        return KeyEventResult.ignored;
      }
    }
    return KeyEventResult.handled;
  }

  Future<void> pause() async {
    paused = true;
    stop();
    final leave = await showDialog<bool>(
      context: context,
      builder: (context) => GamePanel('Weaver nest', [
        Text(
          'Steer with the joystick, arrow keys or WASD. Follow the gold arrow to dig.',
          style: label(18),
        ),
        const SizedBox(height: 12),
        Text(
          'Press Shift + Down Arrow or tap Moby Blast to dig straight down. Space or Dig follows the arrow. Each scoop moves 10 grains. F shoots acid and E lays an egg.',
          style: label(17, mint),
        ),
        const SizedBox(height: 22),
        GameButton('Resume', () => Navigator.pop(context), primary: true),
        const SizedBox(height: 16),
        GameButton('Main menu', () => Navigator.pop(context, true)),
      ]),
    );
    if (!mounted) return;
    if (leave == true) {
      Navigator.pop(context);
    } else {
      paused = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final small = width < 540;
    final side = min(84.0, (width - (small ? 135 : 175)) / 3).clamp(48.0, 84.0);
    Widget action(String name, String? hint, Widget icon, VoidCallback fn) =>
        GameButton(
          '',
          fn,
          hint: hint,
          primary: name == 'Dig',
          height: side,
          width: side,
          glyph: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              icon,
              Text(name, style: label(side * .23, name == 'Dig' ? ink : cream)),
            ],
          ),
        );

    return Scaffold(
      body: SafeArea(
        child: Focus(
          autofocus: true,
          onKeyEvent: key,
          child: Stack(
            fit: StackFit.expand,
            children: [
              WeaverScene(game, zoomOut),
              Positioned(
                top: 14,
                left: 14,
                right: 14,
                child: Row(
                  children: [
                    Expanded(
                      child: FittedBox(
                        alignment: Alignment.centerLeft,
                        fit: BoxFit.scaleDown,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 11,
                          ),
                          decoration: panel(),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.pest_control_rounded,
                                color: gold,
                              ),
                              Text(
                                ' ${game.workers.length + 1}    ',
                                style: label(19),
                              ),
                              const Icon(Icons.egg_rounded, color: cream),
                              Text(
                                ' ${game.eggs.length}    ',
                                style: label(19),
                              ),
                              const Icon(Icons.grid_view_rounded, color: mint),
                              Text(' ${game.tunnels.length}', style: label(19)),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    ToolButton(
                      zoomOut ? Icons.zoom_in_rounded : Icons.zoom_out_rounded,
                      zoomOut ? 'Zoom in' : 'Zoom out',
                      () => setState(() => zoomOut = !zoomOut),
                    ),
                    const SizedBox(width: 10),
                    ToolButton(Icons.pause_rounded, 'Pause', pause),
                  ],
                ),
              ),
              if (game.tick < 7 * WeaverNest.hz &&
                  game.bursts.isEmpty &&
                  game.workers.isEmpty &&
                  game.eggs.isEmpty &&
                  game.queen.cell == const Cell(0, 1))
                Positioned(
                  bottom: small ? 140 : 36,
                  left: small ? 18 : 160,
                  right: small ? 18 : side * 3 + 64,
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Container(
                        decoration: panel(),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 10,
                        ),
                        child: Text(
                          'Space digs ahead  •  Shift + Down Arrow digs down',
                          style: label(17),
                        ),
                      ),
                    ),
                  ),
                ),
              Positioned(
                left: 10,
                bottom: 14,
                child: Transform.scale(
                  scale: small ? .8 : 1,
                  alignment: Alignment.bottomLeft,
                  child: Joystick(stick, (value) {
                    final old = move;
                    setState(() => stick = value);
                    if (move != null && move != old) game.steer(move!);
                  }),
                ),
              ),
              Positioned(
                right: 14,
                bottom: 32 + side,
                child: GameButton(
                  'Moby Blast',
                  () => dig(down: true),
                  hint: 'Moby Blast (Shift + Down Arrow)',
                  icon: Icons.arrow_downward_rounded,
                  width: 152,
                  height: 46,
                ),
              ),
              Positioned(
                right: 14,
                bottom: 22,
                child: Row(
                  children: [
                    action(
                      'Acid',
                      'Shoot acid (F)',
                      Icon(
                        Icons.science_rounded,
                        color: const Color(0xffc4ff45),
                        size: side * .46,
                      ),
                      shoot,
                    ),
                    const SizedBox(width: 10),
                    action(
                      'Egg',
                      'Lay egg (E)',
                      Icon(Icons.egg_rounded, color: cream, size: side * .46),
                      lay,
                    ),
                    const SizedBox(width: 10),
                    Tooltip(
                      message: 'Dig (Space)',
                      child: GestureDetector(
                        onLongPress: dig,
                        child: action(
                          'Dig',
                          null,
                          const CustomPaint(
                            size: Size.square(34),
                            painter: ActionPicture(PictureKind.dig),
                          ),
                          dig,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

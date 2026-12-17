import 'dart:async';
import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../art/nest_scene.dart';
import '../game/colony.dart';
import '../game/nest.dart';
import '../services/device.dart';
import 'hud.dart';
import 'pause_panel.dart';
import 'selection.dart';
import 'world_map.dart';

class Play extends StatefulWidget {
  const Play({required this.colony, required this.device, super.key});
  final Colony colony;
  final Device device;

  @override
  State<Play> createState() => _PlayState();
}

class _PlayState extends State<Play>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  Colony get game => widget.colony;
  late final selection = Selection(game);
  Order order = Order.select;
  Spot? aim;
  int speed = 1;
  late final Ticker ticker;
  Duration previous = Duration.zero;
  bool paused = false;
  bool inactive = false;
  int lastSave = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    ticker = createTicker(_frame)..start();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    inactive = state != AppLifecycleState.resumed;
    if (inactive) _save();
    previous = Duration.zero;
  }

  void _save() {
    lastSave = game.tick;
    unawaited(widget.device.save(game));
  }

  @override
  void dispose() {
    _save();
    WidgetsBinding.instance.removeObserver(this);
    ticker.dispose();
    super.dispose();
  }

  void _frame(Duration elapsed) {
    final delta = elapsed - previous;
    final skip = previous == Duration.zero || paused || inactive;
    previous = elapsed;
    if (skip) return;
    final tick = game.tick;
    final reachedGoal = game.complete;
    game.advance(delta * speed);
    if (order == Order.carry && !game.canCarry) order = Order.select;
    if (!reachedGoal && game.complete) {
      unawaited(_pause(celebrate: true));
    }
    if (tick == game.tick) return;
    if (game.cue case final cue?) {
      unawaited(widget.device.play(cue.name));
      game.cue = null;
    }
    if (game.tick - lastSave >= Colony.hz * 4) _save();
    setState(() {});
  }

  Future<void> _pause({bool map = false, bool celebrate = false}) async {
    if (paused) return;
    paused = true;
    _save();
    if (map) {
      await Navigator.push<void>(
        context,
        MaterialPageRoute(builder: (_) => WorldMap(game)),
      );
    } else {
      final exit = await showDialog<bool>(
        context: context,
        builder: (context) => PausePanel(
          game,
          canSave: widget.device.canSave,
          celebrate: celebrate,
        ),
      );
      if (exit == true && mounted) {
        Navigator.pop(context);
        return;
      }
    }
    previous = Duration.zero;
    paused = false;
  }

  void _action(ActionKey action) {
    final team = selection.ants;
    aim = null;
    final previousOrder = order;
    order = Order.select;
    if (action != ActionKey.add) selection.adding = false;
    void toggle(Order next) {
      if (previousOrder != next) order = next;
    }

    switch (action) {
      case ActionKey.queen:
        selection.replace([game.queen]);
      case ActionKey.add:
        selection.adding = !selection.adding;
      case ActionKey.all:
        selection.replace(game.ants);
      case ActionKey.free:
        for (final a in team) {
          game.release(a);
        }
        team.clear();
      case ActionKey.move:
        toggle(Order.move);
      case ActionKey.dig:
        if (game.slots == 0) {
          for (final ant in team) {
            game.dig(ant, 0);
          }
        } else {
          toggle(Order.dig);
        }
      case ActionKey.carry:
        toggle(Order.carry);
      case ActionKey.food:
      case ActionKey.water:
        for (final ant in team) {
          game.gather(ant, action == ActionKey.food ? Duty.food : Duty.water);
        }
      case ActionKey.lay:
        game.lay();
      case ActionKey.attack:
        if (team.isNotEmpty) game.attack(team);
      case ActionKey.shoot:
        toggle(Order.aim);
    }
  }

  bool get _add =>
      selection.adding || HardwareKeyboard.instance.isControlPressed;
  Spot _spot(Offset p, Size size) =>
      Spot(1200 * p.dx / size.width, 700 * p.dy / size.height);

  void _touch(Offset tap, Size size) {
    final pos = _spot(tap, size);
    double distance(Spot target) => sqrt(
      pow((target.x - pos.x) * size.width / 1200, 2) +
          pow((target.y - pos.y) * size.height / 700, 2),
    );
    final room = sites.reduce(
      (a, b) => distance(a.at) < distance(b.at) ? a : b,
    );
    final i = sites.indexOf(room);
    final scale = min(size.width / 1200, size.height / 700);
    final near = distance(room.at) < max(34, scale * 78);
    final team = selection.ants;
    switch (order) {
      case Order.aim:
        game.shoot(team, pos);
        aim = null;
      case Order.move:
        if (!game.move(team.toList(), pos)) return;
      case Order.carry:
        if (!near || !game.canMoveTo(i)) return;
        for (final ant in team) {
          game.carry(ant, i);
        }
      case Order.dig:
        if (!near) return;
        for (final ant in team) {
          game.dig(ant, i);
        }
      case Order.select:
        final hitAnt = game.ants.any(
          (a) => (tap - selection.body(a, size)).distance < max(25, scale * 42),
        );
        final command = !_add && team.isNotEmpty && !hitAnt;
        if (command && near && game.slots == 0 && i == 0) {
          for (final ant in team) {
            game.dig(ant, 0);
          }
        } else if (command &&
            game.bug != null &&
            distance(game.bug!.at) < max(36, scale * 50)) {
          game.attack(team);
        } else if (command && distance(game.berries) < max(38, scale * 49)) {
          _action(ActionKey.food);
        } else if (command && distance(game.dew) < max(38, scale * 49)) {
          _action(ActionKey.water);
        } else {
          selection.selectAt(tap, size, toggle: _add);
        }
    }
    order = Order.select;
  }

  Widget _field(BuildContext context, BoxConstraints box) {
    final size = box.biggest;
    return MouseRegion(
      cursor: order == Order.aim
          ? SystemMouseCursors.precise
          : SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        dragStartBehavior: DragStartBehavior.down,
        onTapUp: (e) => _touch(e.localPosition, size),
        onPanStart: (e) {
          if (HardwareKeyboard.instance.isShiftPressed) order = Order.select;
          if (order == Order.aim) {
            aim = _spot(e.localPosition, size);
          } else {
            selection.origin = e.localPosition;
          }
        },
        onPanUpdate: (e) {
          if (order == Order.aim) {
            aim = _spot(e.localPosition, size);
          } else if (selection.origin != null) {
            selection.box = Rect.fromPoints(selection.origin!, e.localPosition);
          }
        },
        onPanEnd: (_) {
          if (order == Order.aim && aim != null) {
            game.shoot(selection.ants, aim!);
            aim = null;
          } else {
            selection.finish(size, additive: _add);
          }
          order = Order.select;
        },
        onPanCancel: () {
          aim = null;
          selection.cancel();
        },
        child: Stack(
          fit: StackFit.expand,
          children: [
            RepaintBoundary(
              child: Image.asset(
                'assets/ground.png',
                fit: size.aspectRatio < 1.65 ? BoxFit.fitHeight : BoxFit.fill,
              ),
            ),
            CustomPaint(
              painter: NestScene(
                game,
                selection.ants,
                order,
                aim,
                selection.box,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tiny = MediaQuery.sizeOf(context).width < 600;
    return Scaffold(
      body: SafeArea(
        child: CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.space): () =>
                _action(ActionKey.attack),
            const SingleActivator(LogicalKeyboardKey.escape): () => _pause(),
            const SingleActivator(LogicalKeyboardKey.keyM): () =>
                _pause(map: true),
          },
          child: Focus(
            autofocus: true,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Padding(
                  padding: EdgeInsets.only(bottom: tiny ? 110 : 0),
                  child: LayoutBuilder(builder: _field),
                ),
                Positioned(
                  top: 12,
                  left: tiny ? 6 : 18,
                  right: tiny ? 6 : 18,
                  child: ColonyBar(
                    game,
                    speed,
                    () => speed = speed == 1
                        ? 2
                        : speed == 2
                        ? 4
                        : 1,
                    () => _pause(map: true),
                    _pause,
                  ),
                ),
                Positioned(
                  left: 6,
                  right: 6,
                  bottom: 14,
                  child: ActionDock(game, selection, order, _action),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

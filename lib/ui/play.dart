import 'dart:async';
import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../art/camera.dart';
import '../art/inside_nest.dart';
import '../art/nest_scene.dart';
import '../game/colony.dart';
import '../game/nest.dart';
import '../game/pose.dart';
import '../game/visit.dart';
import '../services/device.dart';
import '../services/friends.dart';
import 'controls.dart';
import 'dig_focus.dart';
import 'hud.dart';
import 'pause_panel.dart';
import 'player_map.dart';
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
  late final friends = Friends(game, onDelivery: _save);
  late final selection = Selection(game);
  Order order = Order.select;
  Spot? aim;
  int speed = 1;
  late final Ticker ticker;
  Duration previous = Duration.zero;
  bool paused = false;
  bool inactive = false;
  int lastSave = 0;
  late bool underground = game.queen.underground;
  late Ant follow = game.queen;
  double yaw = 0;
  double nestYaw = 0;
  double digBearing = 0;
  double digViewTurn = 0;
  bool firstPerson = false;
  bool toolsOpen = false;
  void _hideTools() {
    toolsOpen = false;
    stick = Offset.zero;
  }

  void _toggleTools() => setState(() {
    if (toolsOpen) {
      _hideTools();
    } else {
      toolsOpen = true;
    }
  });

  double lookTurn = 0;
  double lookTilt = 0;
  double? walkYaw;
  double get eyeYaw => pi / 2 - follow.heading + lookTurn;
  double get digYaw => firstPerson ? eyeYaw : nestYaw + digBearing;
  Spot get digDirection => Spot(sin(digYaw), 0, cos(digYaw));
  double pitch = .38;
  double get defaultZoom => firstPerson || underground ? 1 : 2.4;
  late double zoom = defaultZoom;
  double startZoom = 1;
  Offset stick = Offset.zero;
  bool steering = false;
  final digKeys = DigKeys();
  Rival? watching;
  bool defending = false;
  Offset? lastDrag;

  void _toggleView() {
    if (watching != null || selection.ants.isEmpty) return;
    setState(() {
      firstPerson = !firstPerson;
      follow = selection.ants.first;
      underground = follow.underground;
      lookTurn = lookTilt = 0;
      walkYaw = null;
      zoom = defaultZoom;
      order = Order.select;
      aim = null;
      defending = false;
    });
  }

  Camera _camera(Size size) {
    if (firstPerson) {
      return Camera.antEyes(
        size,
        follow,
        game.species,
        tick: game.tick,
        turn: lookTurn,
        tilt: lookTilt,
        zoom: zoom,
      );
    }
    if (underground) {
      if (watching case final rival?) {
        return Camera(
          size,
          rival.tunnels[1].at.above(20),
          nestYaw + pi / 2,
          (pitch + .75).clamp(.4, 1.46),
          555 * zoom,
          underground: true,
        );
      }
      if (defending && game.invasion != null) {
        final wave = game.invasion!;
        final lead = wave.squad.firstOrNull;
        final focus = lead != null && lead.room >= 0
            ? lead.at
            : game.center(wave.entry);
        return Camera(
          size,
          focus.above(30),
          nestYaw,
          (pitch + .6).clamp(.4, 1.46),
          700 * zoom,
          underground: true,
        );
      }
      if (follow.scooping &&
          order == Order.select &&
          selection.ants.contains(follow)) {
        return Camera(
          size,
          follow.at.above(25),
          nestYaw + digViewTurn,
          (pitch + .15).clamp(.28, 1.46),
          318 * modelScale(follow, game.species).clamp(.78, 1.25) * zoom,
          underground: true,
        );
      }
      final walking = follow.roaming && order == Order.select;
      final overview =
          order == Order.dig || game.capacity.skip(1).any((v) => v > 0);
      final distance = overview
          ? max(1210.0, 1470 * min(1.25, size.height / size.width))
          : 950.0;
      return Camera(
        size,
        walking
            ? follow.at.above(22)
            : follow.room >= starterSites.length
            ? game.center(follow.room).above(25)
            : overview
            ? const Spot(600, 419)
            : game.center(0).above(24),
        nestYaw,
        (pitch + .38).clamp(.28, 1.46),
        (walking ? 900.0 : distance) * zoom,
        underground: true,
      );
    }
    final p = follow.room < 0 ? ground(follow.at.x, follow.at.z) : surface;
    final distance = 410 * zoom;
    final behind = Spot(sin(yaw), 0, cos(yaw));
    var tilt = (pitch + max(0.0, zoom - 1) * .10).clamp(.08, 1.46);
    // Lift the camera when the ground rises behind the ant.
    while (tilt < 1.22) {
      final eye = p - behind * (distance * cos(tilt));
      if (p.y - 31 - distance * sin(tilt) < ground(eye.x, eye.z).y - 40) break;
      tilt += .035;
    }
    return Camera(size, p.above(31), yaw, tilt, distance);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    ticker = createTicker(_frame)..start();
    unawaited(friends.goOnline());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    inactive = state != AppLifecycleState.resumed;
    digKeys.reset();
    if (inactive) _save();
    previous = Duration.zero;
  }

  void _save() {
    lastSave = game.tick;
    unawaited(widget.device.save(game));
  }

  @override
  void dispose() {
    friends.dispose();
    game.visit = null;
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
    final visit = game.visit;
    final resting = follow.defeated;
    final entering =
        follow.job?.duty == Duty.enter || follow.job?.duty == Duty.raid;
    final diggingOut = follow.job?.duty == Duty.dig && follow.job!.room < 0;
    if (visit == null) {
      game.advance(delta * speed, walkers: selection.ants, direction: _steer());
    } else {
      final bearing = _bearing();
      final angle = visit.yaw + (bearing ?? 0);
      game.advance(
        delta,
        direction: bearing == null ? null : Spot(sin(angle), 0, cos(angle)),
      );
      if (visit.nest.captured) {
        _leaveNest();
        _visit(visit.nest);
      }
    }
    if (firstPerson) {
      if (selection.ants.isEmpty) {
        firstPerson = false;
      } else {
        follow = selection.ants.first;
        underground = follow.underground;
      }
    }
    if (diggingOut && !follow.underground && underground) _show(false);
    if (visit == null &&
        ((entering && follow.roaming && !underground) || resting) &&
        !follow.defeated &&
        watching == null &&
        selection.ants.contains(follow)) {
      _show(follow.underground);
    }
    if ((defending ||
            (underground && (order == Order.aim || order == Order.attack))) &&
        game.invasion == null) {
      aim = null;
      defending = false;
      order = Order.select;
    }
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

  void _move(Spot target, {bool explore = true}) {
    final team = selection.ants;
    if (team.isEmpty || !game.move(team.toList(), target, explore: explore)) {
      return;
    }
    follow = team.first;
    if (firstPerson) lookTurn = 0;
    defending = false;
    order = Order.select;
    aim = null;
  }

  double? _bearing() {
    final keys = HardwareKeyboard.instance.logicalKeysPressed;
    if (game.visit == null) keys.remove(digKeys.blockedArrow(previous));
    double axis(LogicalKeyboardKey a, LogicalKeyboardKey b) =>
        keys.contains(a) || keys.contains(b) ? 1 : 0;
    final dx =
        axis(LogicalKeyboardKey.keyD, LogicalKeyboardKey.arrowRight) -
        axis(LogicalKeyboardKey.keyA, LogicalKeyboardKey.arrowLeft) +
        stick.dx;
    final dz =
        axis(LogicalKeyboardKey.keyW, LogicalKeyboardKey.arrowUp) -
        axis(LogicalKeyboardKey.keyS, LogicalKeyboardKey.arrowDown) -
        stick.dy;
    return dx * dx + dz * dz < .015 ? null : atan2(dx, dz);
  }

  Spot? _steer() {
    final bearing = _bearing();
    if (bearing == null) {
      walkYaw = null;
      if (steering) {
        for (final ant in selection.ants.where((a) => a.exploring)) {
          game.move(
            [ant],
            ant.room < 0 ? ground(ant.at.x, ant.at.z) : surface,
            explore: true,
          );
        }
        steering = false;
      }
      return null;
    }
    if (selection.ants.isEmpty) return null;
    watching = null;
    defending = false;
    final lead = selection.ants.first;
    // Lock the starting direction for a held key. Otherwise the ant's
    // changing heading would turn a single sideways step into a spin.
    var facing = underground ? nestYaw : yaw;
    if (firstPerson) {
      facing = walkYaw ??= eyeYaw;
      lookTurn = 0;
    }
    final angle = facing + bearing;
    final direction = Spot(sin(angle), 0, cos(angle));
    if (underground) {
      if (game.capacity.first == 0) return null;
      follow = lead;
      if (order != Order.attack && order != Order.aim) order = Order.select;
      digBearing = bearing;
      if (lead.room < 0 &&
          lead.job?.digging != true &&
          lead.path.lastOrNull != 0) {
        game.move([lead], game.center(0));
      }
      return direction;
    }
    final ahead = (lead.room < 0 ? lead.at : surface) + direction * 600;
    final target = ground(ahead.x, ahead.z);
    if (!steering ||
        !lead.exploring ||
        (lead.job!.target! - target).magnitude > 30) {
      final activeOrder = order;
      _move(target);
      if (activeOrder == Order.aim || activeOrder == Order.attack) {
        order = activeOrder;
      }
    }
    steering = true;
    return null;
  }

  void _show(bool inside, {bool keepEyes = false}) {
    if (!keepEyes) firstPerson = false;
    walkYaw = null;
    digKeys.reset();
    steering = false;
    digBearing = 0;
    digViewTurn = 0;
    watching = null;
    defending = false;
    underground = inside;
    if (inside) nestYaw = 0;
    zoom = defaultZoom;
    pitch = .38;
    order = Order.select;
    aim = null;
    selection.cancel();
  }

  void _home() {
    if (selection.ants.isEmpty) return;
    game.returnHome(selection.ants);
    follow = selection.ants.first;
    selection.adding = false;
    _show(game.capacity.first > 0);
  }

  void _deselect() {
    firstPerson = false;
    walkYaw = null;
    digKeys.reset();
    // Stop direct steering, but let a team finish orders already given.
    if (steering) {
      for (final ant in selection.ants.where((a) => a.exploring)) {
        game.move([ant], ant.at, explore: true);
      }
    }
    steering = false;
    stick = Offset.zero;
    defending = false;
    order = Order.select;
    aim = null;
    selection.cancel();
    selection.adding = false;
    selection.ants.clear();
  }

  Future<void> _pause({
    bool map = false,
    bool celebrate = false,
    bool players = false,
  }) async {
    if (paused) return;
    paused = true;
    digKeys.reset();
    _save();
    if (players) {
      final meet = await Navigator.push<bool>(
        context,
        MaterialPageRoute(builder: (_) => PlayerMap(friends, fromGame: true)),
      );
      if (!mounted) return;
      if (meet == true && game.meetingRoom != null) {
        if (selection.ants.isEmpty) selection.replace([game.queen]);
        _show(true);
        _move(game.center(game.meetingRoom!), explore: false);
      }
    } else if (map) {
      final nest = await Navigator.push<Rival>(
        context,
        MaterialPageRoute(
          builder: (_) => WorldMap(
            game,
            friends: friends,
            onVisit: _enterNest,
            onScout: (nest) {
              _show(true);
              watching = nest;
            },
          ),
        ),
      );
      if (mounted && nest != null) _visit(nest);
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

  void _enterNest(Rival nest) {
    if (nest.captured) {
      _visit(nest);
      return;
    }
    stick = Offset.zero;
    _show(follow.underground);
    game.visit = NestVisit(nest);
  }

  void _leaveNest() {
    stick = Offset.zero;
    game.visit = null;
    _show(follow.underground);
  }

  void _visit(Rival nest) {
    if (nest.captured) {
      final recruit = game.recruitedQueen(nest);
      selection.replace([recruit]);
      follow = recruit;
      _show(follow.underground);
    } else {
      if (selection.ants.isEmpty) selection.replace([game.queen]);
      follow = selection.ants.first;
      final direction = nest.at - (follow.room < 0 ? follow.at : surface);
      yaw = atan2(direction.x, direction.z);
      game.raid(selection.ants, nest);
      _show(false);
    }
  }

  void _defend() {
    if (selection.ants.isEmpty) selection.replace(game.ants);
    game.defend(selection.ants);
    follow = selection.ants.first;
    _show(true);
    defending = true;
  }

  void _tunnel({bool down = false, bool up = false, int? side}) {
    if (selection.ants.isEmpty) return;
    final diagonal = side ?? digKeys.side;
    digKeys.clearTaps();
    if (watching != null) _show(true);
    follow = selection.ants.first;
    if (up && !follow.underground) {
      game.say('Already on the surface!');
      return;
    }
    if (!underground) {
      _show(true, keepEyes: true);
      nestYaw = !down && _bearing() == null ? pi / 2 - follow.heading : yaw;
    }
    digBearing = _bearing() ?? digBearing;
    // Keep left and right aligned with the view during vertical scoops.
    digViewTurn = !up && !down && cos(digBearing).abs() > .8 ? -1.15 : 0;
    final heading = pi / 2 - digYaw;
    final screenYaw = firstPerson ? eyeYaw : nestYaw;
    if (firstPerson && !up && !down) lookTurn = 0;
    game.digStep(
      follow,
      heading: heading,
      down: down,
      up: up,
      sideways: Spot(cos(screenYaw), 0, -sin(screenYaw)) * diagonal.toDouble(),
    );
    order = Order.select;
    aim = null;
  }

  Widget _digRow({required bool up}) {
    final direction = up ? 'up' : 'down';
    Widget diagonal(int side) => GameButton(
      '',
      () => _tunnel(down: !up, up: up, side: side),
      hint: 'Dig $direction ${side < 0 ? 'left' : 'right'}',
      glyph: Transform.rotate(
        angle: side * (up ? pi / 4 : 3 * pi / 4),
        child: const Icon(Icons.arrow_upward_rounded, color: cream, size: 18),
      ),
      primary: digKeys.side == side,
      width: 34,
      height: 34,
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        diagonal(-1),
        const SizedBox(width: 5),
        GameButton(
          'Dig $direction',
          () => _tunnel(down: !up, up: up, side: 0),
          hint: 'Dig $direction one scoop (${up ? 'Enter' : 'Shift'})',
          icon: up ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded,
          width: 92,
          height: 34,
        ),
        const SizedBox(width: 5),
        diagonal(1),
      ],
    );
  }

  void _action(ActionKey action) {
    if (watching != null) _show(true);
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
        final queens = game.queens.toList();
        final current = team.length == 1 ? queens.indexOf(team.first) : -1;
        follow = queens[(current + 1) % queens.length];
        selection.replace([follow]);
        _show(follow.underground, keepEyes: true);
        lookTurn = lookTilt = 0;
      case ActionKey.add:
        selection.adding = !selection.adding;
      case ActionKey.all:
        selection.replace(game.ants);
      case ActionKey.clear:
        _deselect();
      case ActionKey.free:
        for (final a in team) {
          game.release(a);
        }
        team.clear();
      case ActionKey.move:
        toggle(Order.move);
      case ActionKey.dig:
        if (team.isNotEmpty) follow = team.first;
        _show(true, keepEyes: game.slots == 0);
        if (game.slots == 0) {
          for (final ant in team) {
            game.dig(ant, 0);
          }
        } else {
          toggle(Order.dig);
        }
      case ActionKey.carry:
        if (!underground || firstPerson) _show(true);
        toggle(Order.carry);
      case ActionKey.food:
      case ActionKey.water:
        for (final ant in team) {
          game.gather(ant, action == ActionKey.food ? Duty.food : Duty.water);
        }
      case ActionKey.lay:
        final mother = team.where(game.canLayWith).firstOrNull;
        if (mother != null && game.lay(mother)) {
          follow = mother;
          if (!underground) _show(true);
        }
      case ActionKey.attack:
        if (team.isEmpty) return;
        if (underground && game.invasion == null) _show(false);
        toggle(Order.attack);
      case ActionKey.shoot:
        if (underground && game.invasion == null) _show(false);
        toggle(Order.aim);
    }
  }

  bool get _add =>
      selection.adding || HardwareKeyboard.instance.isControlPressed;
  Rival? _flagAt(Offset tap, Camera cam) {
    for (final nest in game.rivals) {
      if (!cam.visible(nest.at, 130) || nest.at.distanceTo(cam.focus) >= 1650) {
        continue;
      }
      final label = cam.screen(nest.flag.above(21));
      if (((cam.viewer == null ||
                  order == Order.aim ||
                  order == Order.attack) &&
              cam.fitsHillLabel(label) &&
              Rect.fromCenter(
                center: label,
                width: 124,
                height: 32,
              ).contains(tap)) ||
          (cam.screen(nest.at.above(42)) - tap).distance <
              max(30, 71 * cam.focal / max(1.0, cam.project(nest.at).z))) {
        return nest;
      }
    }
    return null;
  }

  bool _hit(Offset tap, Camera cam, Spot point, double radius) {
    final depth = cam.project(point).z;
    return depth > 8 &&
        (cam.screen(point) - tap).distance <
            max(27, radius * cam.focal / depth);
  }

  Ant? _foeAt(Offset tap, Camera cam) {
    final foes = cam.underground
        ? game.invasion?.squad ?? const <Ant>[]
        : game.rivals
              .where((r) => r.at.distanceTo(cam.focus) < 1650)
              .expand((r) => r.defenders);
    Ant? nearest;
    var best = double.infinity;
    for (final foe in foes) {
      if (foe.defeated) continue;
      final p = foe.at.above(18);
      if (!_hit(tap, cam, p, cam.underground ? 42 : 33)) continue;
      final distance = (cam.screen(p) - tap).distance;
      if (distance < best) {
        nearest = foe;
        best = distance;
      }
    }
    return nearest;
  }

  Spot? _podAt(Offset tap, Camera cam) {
    for (final (x, z) in cam.pods) {
      final p = podCenter(x, z);
      if (!game.openedPods.contains((x, z)) && _hit(tap, cam, p, 35)) return p;
    }
    return null;
  }

  bool _visitorAt(Offset tap, Camera cam) {
    final bug = game.bug;
    if (bug == null) return false;
    final label = cam.screen(bug.at.above(bug.large ? 101 : 74));
    return _hit(tap, cam, bug.at.above(24), bug.large ? 82 : 55) ||
        Rect.fromCenter(center: label, width: 124, height: 32).contains(tap);
  }

  Spot? _aimAt(Offset tap, Camera cam) {
    if (cam.underground) {
      final foe = _foeAt(tap, cam);
      if (foe != null) return foe.at.above(18);
      final wave = game.invasion;
      return wave == null ? null : cam.atDepth(tap, game.center(wave.entry).y);
    }
    if (_visitorAt(tap, cam)) return game.bug!.at.above(22);
    final nest = _flagAt(tap, cam);
    if (nest != null && !nest.captured) return nest.at.above(42);
    return _foeAt(tap, cam)?.at.above(18) ??
        _podAt(tap, cam) ??
        cam.groundAt(tap);
  }

  void _attackAt(Offset tap, Camera cam) {
    final team = selection.ants;
    if (team.isEmpty) return;
    final foe = _foeAt(tap, cam);
    if (foe != null) {
      game.strike(team, foe.at, foe: foe);
    } else if (cam.underground) {
      // Tap the entrance ring to intercept attackers still in their tunnel.
      final wave = game.invasion;
      if (wave == null || !_hit(tap, cam, game.center(wave.entry), 128)) return;
      game.defend(team);
    } else if (_visitorAt(tap, cam)) {
      game.attack(team);
    } else {
      final nest = _flagAt(tap, cam);
      if (nest != null && !nest.captured) {
        game.raid(team, nest);
      } else {
        final point = _podAt(tap, cam) ?? cam.groundAt(tap);
        if (point == null) return;
        game.strike(team, point);
      }
    }
    follow = team.first;
    order = Order.select;
  }

  void _touch(Offset tap, Camera cam) {
    if (watching != null) return;
    final team = selection.ants;
    if (order == Order.attack) {
      _attackAt(tap, cam);
      return;
    }
    if (order == Order.aim) {
      final target = _aimAt(tap, cam);
      if (target != null) game.shoot(team, target);
      aim = null;
      return;
    }
    if (order == Order.select && selection.selectAt(tap, cam, toggle: _add)) {
      if (team.isNotEmpty && (!_add || firstPerson)) {
        follow = team.first;
        lookTurn = lookTilt = 0;
        walkYaw = null;
      }
      return;
    }
    if (_add || team.isEmpty) return;
    if (underground) {
      if (firstPerson) {
        if (follow.room < 0) return;
        final hit = cam.atDepth(tap, game.center(follow.room).y);
        if (hit != null) _move(hit, explore: false);
        return;
      }
      double distance(int i) => (cam.screen(game.center(i)) - tap).distance;
      final choices = game.sites.asMap().keys.where(
        (i) => game.capacity[i] > 0 || order == Order.dig && game.canDig(i),
      );
      if (choices.isEmpty) return;
      final i = choices.reduce((a, b) => distance(a) < distance(b) ? a : b);
      if (distance(i) >
          max(30, cam.focal * 100 / max(1.0, cam.project(game.center(i)).z))) {
        if (order == Order.select) team.clear();
        return;
      }
      if (order == Order.dig || order == Order.carry) {
        if (order == Order.dig) follow = team.first;
        for (final ant in team) {
          if (order == Order.dig) {
            game.dig(ant, i);
          } else {
            game.carry(ant, i);
          }
        }
        order = Order.select;
      } else if (game.capacity[i] > 0) {
        final center = game.center(i);
        final point = cam.atDepth(tap, center.y);
        _move(
          point != null && point.distanceTo(center) < 100 ? point : center,
          explore: false,
        );
      }
      return;
    }
    bool near(Spot point) =>
        cam.visible(point, 55) &&
        (cam.screen(point.above(22)) - tap).distance <
            max(28, 44 * cam.focal / max(1.0, cam.project(point).z));
    if (order == Order.select) {
      if (game.bug != null && near(game.bug!.at)) {
        game.attack(team);
        return;
      }
      final nest = _flagAt(tap, cam);
      if (nest != null) {
        _visit(nest);
        return;
      }
      if (near(game.berries) || near(game.dew)) {
        _action(near(game.berries) ? ActionKey.food : ActionKey.water);
        return;
      }
    }
    final hit = cam.groundAt(tap);
    if (hit != null) _move(hit, explore: order != Order.move);
  }

  Widget _field(BuildContext context, BoxConstraints box) {
    final cam = _camera(box.biggest);
    return MouseRegion(
      cursor: order == Order.aim || order == Order.attack
          ? SystemMouseCursors.precise
          : SystemMouseCursors.grab,
      child: Listener(
        onPointerSignal: (event) {
          if (event is PointerScrollEvent) {
            setState(
              () => zoom = (zoom * exp(event.scrollDelta.dy * .001)).clamp(
                .56,
                2.6,
              ),
            );
          }
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          dragStartBehavior: DragStartBehavior.down,
          onTapUp: (e) {
            _hideTools();
            _touch(e.localPosition, cam);
          },
          onScaleStart: (e) {
            _hideTools();
            startZoom = zoom;
            lastDrag = e.localFocalPoint;
            if (HardwareKeyboard.instance.isShiftPressed || _add) {
              order = Order.select;
              selection.origin = e.localFocalPoint;
            } else if (order == Order.aim) {
              aim = _aimAt(e.localFocalPoint, cam);
            }
          },
          onScaleUpdate: (e) {
            final pos = e.localFocalPoint;
            final delta = pos - (lastDrag ?? pos);
            lastDrag = pos;
            setState(() {
              if (e.pointerCount > 1) {
                zoom = (startZoom / e.scale).clamp(.56, 2.6);
                aim = null;
              } else if (selection.origin != null) {
                selection.box = Rect.fromPoints(selection.origin!, pos);
              } else if (order == Order.aim) {
                aim = _aimAt(pos, cam);
              } else if (firstPerson) {
                if (walkYaw != null) {
                  walkYaw = walkYaw! - delta.dx * .007;
                } else {
                  lookTurn -= delta.dx * .007;
                }
                lookTilt = (lookTilt - delta.dy * .006).clamp(-1.1, 1.1);
              } else {
                if (underground) {
                  nestYaw -= delta.dx * .007;
                } else {
                  yaw -= delta.dx * .007;
                }
                pitch = (pitch - delta.dy * .006).clamp(.22, 1.22);
              }
            });
          },
          onScaleEnd: (_) {
            if (selection.origin != null) {
              selection.finish(cam, additive: _add);
            } else if (aim != null && order == Order.aim) {
              game.shoot(selection.ants, aim!);
            }
            aim = null;
            lastDrag = null;
          },
          child: WorldView(
            painter: NestScene(
              game,
              selection.ants,
              order,
              aim,
              selection.box,
              cam,
              digDirection: digDirection,
            ),
          ),
        ),
      ),
    );
  }

  Widget _colonyArrow(Rival nest) {
    final target = underground ? game.center(nest.room!) : nest.at;
    final from = (follow.room >= 0) == underground ? follow.at : surface;
    final delta = target - from;
    final angle = atan2(delta.x, delta.z) - (underground ? nestYaw : yaw);
    final joining = nest.diggingUntil != null;
    final arrived = !joining && delta.magnitude < 85;
    return GameButton(
      joining ? 'Dig to ${nest.name}' : nest.name,
      () {
        if (joining) game.openLink(nest);
        _visit(nest);
      },
      hint: joining ? 'Connect ${nest.name}' : 'Find ${nest.name} queen',
      glyph: Transform.rotate(
        angle: arrived ? 0 : angle,
        child: Icon(
          arrived ? Icons.location_on_rounded : Icons.arrow_upward_rounded,
          size: 28,
          color: const Color(0xff9bff9b),
        ),
      ),
      height: 34,
      width: 112,
    );
  }

  Widget _joystick() =>
      Joystick(stick, (value) => setState(() => stick = value));

  Widget _inside(NestVisit visit) {
    void leave() => setState(_leaveNest);
    return Scaffold(
      body: SafeArea(
        child: CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.escape): leave,
            const SingleActivator(LogicalKeyboardKey.home): leave,
            const SingleActivator(LogicalKeyboardKey.keyQ): visit.goToQueen,
          },
          child: Focus(
            autofocus: true,
            child: Stack(
              fit: StackFit.expand,
              children: [
                LayoutBuilder(
                  builder: (context, box) {
                    final cam = scoutCamera(visit, box.biggest);
                    return Listener(
                      onPointerSignal: (event) {
                        if (event is PointerScrollEvent) {
                          visit.zoom =
                              (visit.zoom * exp(-event.scrollDelta.dy * .001))
                                  .clamp(.8, 1.65);
                        }
                      },
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTapUp: (event) {
                          final spot = pathAt(cam, event.localPosition);
                          if (spot != null) visit.walkTo(spot);
                        },
                        onScaleStart: (event) => startZoom = visit.zoom,
                        onScaleUpdate: (event) {
                          if (event.pointerCount > 1) {
                            visit.zoom = (startZoom * event.scale).clamp(
                              .8,
                              1.65,
                            );
                          } else {
                            visit.yaw -= event.focalPointDelta.dx * .005;
                            visit.tilt =
                                (visit.tilt - event.focalPointDelta.dy * .004)
                                    .clamp(-.85, .95);
                          }
                        },
                        child: InsideNest(visit, game.tick, cam),
                      ),
                    );
                  },
                ),
                Positioned(
                  top: 14,
                  left: 14,
                  right: 14,
                  child: Row(
                    children: [
                      GameButton(
                        'Leave',
                        leave,
                        hint: 'Leave nest',
                        icon: Icons.arrow_back_rounded,
                        width: 118,
                        height: 46,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Center(
                          child: DecoratedBox(
                            decoration: panel(),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 15,
                                vertical: 9,
                              ),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  '${visit.nest.name}  •  ${visit.inNursery ? "Nursery" : "Entrance"}',
                                  style: label(18, gold),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ToolButton(
                        Icons.pause_rounded,
                        'Pause',
                        () => _pause(),
                        size: 46,
                      ),
                    ],
                  ),
                ),
                Positioned(left: 20, bottom: 24, child: _joystick()),
                Positioned(
                  top: 78,
                  left: 12,
                  right: 12,
                  child: FriendRequest(friends),
                ),
                Positioned(
                  right: 20,
                  bottom: 44,
                  child: GameButton(
                    'Find queen',
                    () => setState(visit.goToQueen),
                    primary: true,
                    icon: Icons.explore_rounded,
                    width: 155,
                    height: 50,
                  ),
                ),
                if (MediaQuery.sizeOf(context).width > 480)
                  Positioned(
                    bottom: 16,
                    left: 156,
                    right: 186,
                    child: IgnorePointer(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: DecoratedBox(
                          decoration: panel(),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 7,
                            ),
                            child: Text(
                              visit.guided ? 'Walking to the queen…' : 'Drag to look around  •  Tap the ground to walk',
                              style: label(16),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (game.visit case final visit?) return _inside(visit);
    final tiny = MediaQuery.sizeOf(context).width < 600;
    final destination =
        watching ?? game.rivals.where((n) => !n.captured).firstOrNull;
    final edge = underground && selection.ants.isNotEmpty
        ? game.facingTunnel(selection.ants.first, digDirection)
        : null;
    return Scaffold(
      body: SafeArea(
        child: CallbackShortcuts(
          bindings: {
            const SingleActivator(
              LogicalKeyboardKey.digit1,
              includeRepeats: false,
            ): _toggleView,
            const SingleActivator(
              LogicalKeyboardKey.numpad1,
              includeRepeats: false,
            ): _toggleView,
            const SingleActivator(
              LogicalKeyboardKey.keyT,
              includeRepeats: false,
            ): _toggleTools,
            const SingleActivator(LogicalKeyboardKey.home): _home,
            const SingleActivator(LogicalKeyboardKey.keyX): _deselect,
            const SingleActivator(LogicalKeyboardKey.keyF): () {
              if (selection.ants.isNotEmpty) _action(ActionKey.shoot);
            },
            const SingleActivator(
              LogicalKeyboardKey.space,
              includeRepeats: false,
            ): _tunnel,
            const SingleActivator(LogicalKeyboardKey.keyE): () =>
                _action(ActionKey.attack),
            const SingleActivator(LogicalKeyboardKey.escape): () => _pause(),
            const SingleActivator(LogicalKeyboardKey.keyM): () =>
                _pause(map: true),
          },
          child: DigFocus(
            onShiftTap: () => _tunnel(down: true),
            onKeyEvent: (_, event) =>
                digKeys.handle(event, previous, onUp: () => _tunnel(up: true)),
            child: Stack(
              fit: StackFit.expand,
              children: [
                LayoutBuilder(builder: _field),
                if (toolsOpen && watching == null && selection.ants.isNotEmpty)
                  Positioned(
                    left: 12,
                    bottom: tiny ? 190 : 108,
                    child: _joystick(),
                  ),
                if (toolsOpen && watching == null && selection.ants.isNotEmpty)
                  Positioned(
                    right: 12,
                    bottom: tiny ? 190 : 108,
                    child: Column(
                      children: [
                        _digRow(up: true),
                        const SizedBox(height: 6),
                        _digRow(up: false),
                        const SizedBox(height: 6),
                        GameButton(
                          edge == null
                              ? 'Tunnel'
                              : game.walls.contains(edge)
                              ? 'Dig wall'
                              : 'Wall',
                          _tunnel,
                          icon: Icons.construction_rounded,
                          hint: edge == null
                              ? 'Dig tunnel'
                              : game.walls.contains(edge)
                              ? 'Dig through wall'
                              : 'Build wall',
                          width: 98,
                          height: 34,
                        ),
                      ],
                    ),
                  ),
                Positioned(
                  top: 49,
                  right: 10,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      if (destination != null &&
                          (watching != null || game.invasion == null))
                        Padding(
                          padding: const EdgeInsets.only(bottom: 9),
                          child: GameButton(
                            'Visit ${destination.name}',
                            () => setState(() => _enterNest(destination)),
                            icon: Icons.travel_explore_rounded,
                            width: 115,
                            height: 33,
                            hint: 'Enter ${destination.name}',
                          ),
                        ),
                      if (game.invasion != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 9),
                          child: GameButton(
                            'Defend',
                            _defend,
                            icon: Icons.shield_rounded,
                            primary: true,
                            width: 115,
                            height: 33,
                          ),
                        ),
                      for (final nest
                          in (game.rivals.where((r) => r.captured).toList()
                                ..sort(
                                  (a, b) => (b.diggingUntil ?? 0).compareTo(
                                    a.diggingUntil ?? 0,
                                  ),
                                ))
                              .take(2))
                        Padding(
                          padding: const EdgeInsets.only(bottom: 9),
                          child: _colonyArrow(nest),
                        ),
                    ],
                  ),
                ),
                Positioned(
                  top: 49,
                  left: 10,
                  child: Row(
                    children: [
                      if (watching case final nest?)
                        GameButton(
                          'Leave ${nest.name}',
                          () => _show(follow.underground),
                          width: 115,
                          height: 33,
                          icon: Icons.arrow_back_rounded,
                        )
                      else if (game.slots > 0 || underground)
                        GameButton(
                          underground ? 'Surface' : 'Nest',
                          () => _show(!underground),
                          hint: underground ? 'View surface' : 'View nest',
                          icon: underground
                              ? Icons.wb_sunny_rounded
                              : Icons.hive_rounded,
                          height: 33,
                          width: 89,
                        ),
                      if (watching == null && selection.ants.isNotEmpty) ...[
                        if (game.slots > 0 || underground)
                          const SizedBox(width: 6),
                        GameButton(
                          tiny ? '' : 'Home',
                          _home,
                          icon: Icons.home_rounded,
                          hint: 'Return to nest',
                          width: tiny ? 34 : 80,
                          height: 33,
                        ),
                        const SizedBox(width: 6),
                        GameButton(
                          tiny
                              ? ''
                              : firstPerson
                              ? 'Zoom out'
                              : 'Ant eyes',
                          _toggleView,
                          icon: firstPerson
                              ? Icons.zoom_out_rounded
                              : Icons.visibility_rounded,
                          hint: firstPerson
                              ? 'Exit ant view (1)'
                              : 'See through ant eyes (1)',
                          primary: firstPerson,
                          width: tiny ? 34 : 94,
                          height: 33,
                        ),
                      ],
                    ],
                  ),
                ),
                Positioned(
                  top: 8,
                  left: tiny ? 5 : 10,
                  right: tiny ? 5 : 10,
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
                    online: OnlineButton(friends, () => _pause(players: true)),
                  ),
                ),
                Positioned(
                  top: 92,
                  left: 12,
                  right: 12,
                  child: FriendRequest(friends),
                ),
                Positioned(
                  left: 6,
                  right: 6,
                  bottom: 10,
                  child: watching == null
                      ? ActionDock(
                          game,
                          selection,
                          order,
                          _action,
                          open: toolsOpen,
                          toggle: _toggleTools,
                        )
                      : Center(
                          child: Container(
                            decoration: panel(),
                            padding: const EdgeInsets.all(14),
                            child: Text(
                              '${watching!.name}  •  ${watching!.population} ants  •  ${watching!.eggs} eggs  •  ${watching!.tunnels.length} rooms',
                              style: label(18),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

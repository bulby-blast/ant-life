import 'package:material_ui/material_ui.dart';

import '../art/action_picture.dart';
import '../art/nest_scene.dart';
import '../game/colony.dart';
import '../game/nest.dart';
import '../game/pose.dart';
import 'controls.dart';
import 'selection.dart';

class ColonyBar extends StatelessWidget {
  const ColonyBar(
    this.game,
    this.speed,
    this.onSpeed,
    this.onMap,
    this.onPause, {
    required this.online,
    super.key,
  });
  final Colony game;
  final Widget online;
  final int speed;
  final VoidCallback onSpeed, onMap, onPause;

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width > 1040;
    return Row(
      children: [
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: Container(
              height: 32,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              decoration: panel(),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final (icon, title, value) in [
                      (
                        Icons.pest_control_rounded,
                        'Workers',
                        '${game.workers}',
                      ),
                      (Icons.star_rounded, 'Queens', '${game.queens.length}'),
                      (Icons.shield_rounded, 'Army', '${game.army}'),
                      (Icons.egg_rounded, 'Eggs', '${game.eggs.length}'),
                      (Icons.restaurant_rounded, 'Food', '${game.food}'),
                      (Icons.water_drop_rounded, 'Water', '${game.water}'),
                      (Icons.emoji_events_rounded, 'Wins', '${game.victories}'),
                    ])
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Tooltip(
                          message: title,
                          child: Row(
                            children: [
                              Icon(
                                icon,
                                color: icon == Icons.water_drop_rounded
                                    ? Colors.lightBlueAccent
                                    : icon == Icons.restaurant_rounded
                                    ? const Color(0xffff9384)
                                    : gold,
                                size: 16,
                              ),
                              const SizedBox(width: 3),
                              if (wide) Text('$title ', style: label(12, mint)),
                              Text(value, style: label(13)),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 6),
        online,
        const SizedBox(width: 6),
        GameButton(
          '$speed×',
          onSpeed,
          height: 32,
          width: 44,
          hint: 'Change speed',
          primary: speed > 1,
        ),
        const SizedBox(width: 6),
        GameButton(
          wide ? 'Map' : '',
          onMap,
          height: 32,
          width: wide ? 72 : 34,
          hint: 'World map',
          icon: Icons.map_rounded,
        ),
        const SizedBox(width: 6),
        ToolButton(Icons.pause_rounded, 'Pause', onPause, size: 32),
      ],
    );
  }
}

enum ActionKey {
  queen,
  add,
  all,
  clear,
  free,
  move,
  dig,
  lay,
  carry,
  food,
  water,
  attack,
  shoot,
}

class ActionDock extends StatelessWidget {
  const ActionDock(
    this.game,
    this.selection,
    this.order,
    this.onAction, {
    required this.open,
    required this.toggle,
    super.key,
  });
  final Colony game;
  final Selection selection;
  final Order order;
  final ValueChanged<ActionKey> onAction;
  final bool open;
  final VoidCallback toggle;

  @override
  Widget build(BuildContext context) {
    final ants = selection.ants;
    final width = MediaQuery.sizeOf(context).width;
    final size = ((width - 90) / 13).clamp(32.0, 38.0);
    final queens = ants.where((a) => a.caste == Caste.queen);
    final ready = queens.any(game.canLayWith);
    final waits = queens
        .map((q) => game.seconds(q.eggReadyAt))
        .where((s) => s > 0);
    final recharge = ready || waits.isEmpty
        ? null
        : waits.reduce((a, b) => a < b ? a : b);
    final worker = ants.any((a) => a.caste == Caste.worker);
    final active = ants.isNotEmpty;
    Widget button(
      ActionKey key,
      String hint, {
      IconData? icon,
      bool highlight = false,
      bool enabled = true,
      Widget? glyph,
      int? count,
    }) {
      return Stack(
        clipBehavior: Clip.none,
        children: [
          GameButton(
            '',
            enabled ? () => onAction(key) : null,
            key: ValueKey(key),
            hint: hint,
            height: size,
            width: size,
            primary: highlight,
            icon: icon,
            glyph: glyph,
          ),
          if (count != null)
            Positioned(
              right: -4,
              top: -6,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: ink,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: gold),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 2,
                    ),
                    child: Text(
                      key == ActionKey.lay ? '${count}s' : '$count',
                      style: label(13),
                    ),
                  ),
                ),
              ),
            ),
        ],
      );
    }

    Widget picture(PictureKind key) =>
        CustomPaint(size: const Size.square(23), painter: ActionPicture(key));
    final lead = ants.firstOrNull;
    final hint =
        open ||
        order != Order.select ||
        selection.adding ||
        lead?.job?.digging == true ||
        lead?.defeated == true ||
        game.tick < game.messageUntil ||
        game.invasion != null;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (hint)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: panel(radius: 14),
              child: Text(
                _hint(),
                style: label(12),
                textAlign: TextAlign.center,
              ),
            ),
          ),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 6,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            GameButton(
              open ? 'Hide' : 'Tools',
              toggle,
              icon: open ? Icons.close_rounded : Icons.apps_rounded,
              hint: open ? 'Hide tools' : 'Show tools',
              primary: !open,
              width: 78,
              height: 34,
            ),
            if (lead != null && (open || lead.hp < lead.maximum))
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
                decoration: panel(radius: 16),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.favorite_rounded,
                      color: Color(0xffff817c),
                      size: 14,
                    ),
                    const SizedBox(width: 3),
                    Text('${lead.hp}/${lead.maximum}', style: label(12)),
                  ],
                ),
              ),
            if (open) ...[
              button(
                ActionKey.queen,
                'Select queen',
                glyph: picture(PictureKind.queen),
              ),
              button(
                ActionKey.add,
                'Add or remove ants',
                icon: Icons.group_add_rounded,
                highlight: selection.adding,
                count: ants.length,
              ),
              button(
                ActionKey.all,
                'Select all',
                icon: Icons.select_all_rounded,
              ),
              if (active) ...[
                button(
                  ActionKey.clear,
                  'Deselect ants (X)',
                  icon: Icons.deselect_rounded,
                ),
                button(
                  ActionKey.free,
                  'Return to automatic work',
                  icon: Icons.autorenew_rounded,
                ),
                button(
                  ActionKey.move,
                  'Move',
                  icon: Icons.place_rounded,
                  highlight: order == Order.move,
                ),
                button(
                  ActionKey.dig,
                  'Dig',
                  glyph: picture(PictureKind.dig),
                  highlight:
                      order == Order.dig ||
                      game.slots == 0 && game.digging.first == 0,
                ),
                if (queens.isNotEmpty)
                  button(
                    ActionKey.lay,
                    'Lay egg',
                    icon: Icons.egg_rounded,
                    count: recharge,
                    enabled: ready,
                    highlight: ready,
                  ),
                if (worker)
                  button(
                    ActionKey.carry,
                    'Carry egg',
                    glyph: picture(PictureKind.carry),
                    enabled: game.canCarry,
                    highlight: order == Order.carry,
                  ),
                button(
                  ActionKey.food,
                  'Gather food',
                  glyph: picture(PictureKind.food),
                  highlight: game.food == 0,
                ),
                button(
                  ActionKey.water,
                  'Gather water',
                  glyph: picture(PictureKind.water),
                  highlight: game.water == 0,
                ),
                button(
                  ActionKey.attack,
                  'Attack',
                  glyph: picture(PictureKind.attack),
                  highlight: order == Order.attack,
                ),
                button(
                  ActionKey.shoot,
                  'Shoot acid',
                  glyph: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.science_rounded,
                        size: size * .44,
                        color: order == Order.aim
                            ? ink
                            : const Color(0xffd4ff57),
                      ),
                      Text(
                        'Acid',
                        style: label(10, order == Order.aim ? ink : cream),
                      ),
                    ],
                  ),
                  highlight: order == Order.aim,
                  count: game.venomReady > game.tick
                      ? game.seconds(game.venomReady)
                      : null,
                ),
              ],
            ],
          ],
        ),
      ],
    );
  }

  String _hint() {
    if (selection.ants.firstOrNull case final ant? when ant.defeated) {
      return 'Resting  •  Back home in ${game.seconds(ant.stunnedUntil)}s';
    }
    switch (order) {
      case Order.move:
        return 'Tap the surface or an open chamber.';
      case Order.dig:
        return 'Choose + to dig or widen a room. Tunnel digs ahead.';
      case Order.carry:
        return 'Choose a chamber with an arrow.';
      case Order.attack:
        return 'Tap an enemy, a red flag or a seed pod to attack. Tap the sword again to cancel.';
      case Order.aim:
        if (game.tick < game.venomReady) return 'Acid recharging…';
        if (game.tick < game.messageUntil &&
            game.tick < game.venomReady + Colony.hz) {
          return game.message;
        }
        if (game.invasion != null) {
          return 'Tap a red invader underground or a red flag outside.';
        }
        return 'Tap a bug, red flag or purple pod. Tap Acid again to stop.';
      case Order.select:
        break;
    }
    if (selection.adding) {
      return 'Tap ants to add or remove them. Drag to include a group.';
    }
    if (selection.ants.isEmpty) {
      return 'Tap an ant or use group + to select a team.';
    }
    if (selection.ants.first.job case final job? when job.digging) {
      if (job.scoopsLeft != null) {
        final count = game.grainsDug(job);
        return job.waitingForGrain
            ? '${Scoop.grains} grains tossed  •  $count of ${Colony.chamberGrains} scoops  •  Shift down  •  Enter up  •  Space to continue'
            : 'Scooping ${Scoop.grains} grains of soil…';
      }
      final total = job.duty == Duty.digWall
          ? Colony.wallGrains
          : Colony.chamberGrains;
      return 'Digging  •  ${game.grainsDug(job)} of $total grains tossed';
    }
    if (game.tick < game.messageUntil) return game.message;
    if (game.invasion case final wave?) {
      return '${game.rivals[wave.source].name} invasion! ${wave.squad.length} raiders • Tap Defend or use acid inside.';
    }
    for (final ant in selection.ants) {
      if (ant.job case Job(duty: Duty.raid, room: final index)) {
        final rival = game.rivals[index];
        return 'Raiding ${rival.name}  •  ${rival.hp}/${rival.strength} HP  •  Aim acid at the red flag!';
      }
    }
    if (selection.ants.any((ant) => ant.exploring)) {
      return 'Drag to look around. Tap the ground or use the joystick to walk.';
    }
    if (game.slots == 0) {
      return game.digging.first > 0
          ? 'Digging your first chamber…'
          : 'Drag to look around. Use the joystick to walk or the shovel to dig.';
    }
    if (game.attacking) {
      return '${game.bug!.name}  •  ${game.inReach} of ${game.bug!.kind.minimum} ants in reach';
    }
    if (selection.ants.first.roaming) {
      return 'Shift digs down, Enter digs up. Double-tap ↓ for left or ↑ for right.';
    }
    if (game.laid == 0 && selection.ants.any(game.canLayWith)) {
      if (game.autoLay) {
        return 'Tap the egg or let your queen rest in a chamber to lay it herself.';
      }
      return 'Your nest is ready. Select the queen and lay an egg!';
    }
    if (selection.ants.length == 1) {
      final ant = selection.ants.first;
      final job = ant.job;
      if (job != null) {
        final action = switch (job.duty) {
          Duty.move => 'Moving',
          Duty.roam => 'Walking in the nest',
          Duty.explore => 'Exploring',
          Duty.food => 'Fetching food',
          Duty.water => 'Fetching water',
          Duty.dig || Duty.digWall => 'Digging',
          Duty.carry => 'Moving an egg',
          Duty.attack => 'Hunting',
          Duty.strike => 'Attacking',
          Duty.defend => 'Defending the nest',
          Duty.enter => 'Entering the captured nest',
          Duty.raid => 'Raiding ${game.rivals[job.room].name}',
        };
        return '${ant.caste.name} #${ant.id}  •  $action${job.manual ? "" : "  •  Auto"}';
      }
    }
    return '${selection.ants.length} selected   •   ${game.hatched} hatched   •   ${game.rivals.where((r) => r.captured).length}/${game.rivals.length} nests won';
  }
}

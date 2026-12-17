import 'package:material_ui/material_ui.dart';

import '../art/action_picture.dart';
import '../art/nest_scene.dart';
import '../game/colony.dart';
import '../game/nest.dart';
import 'controls.dart';
import 'selection.dart';

class ColonyBar extends StatelessWidget {
  const ColonyBar(
    this.game,
    this.speed,
    this.onSpeed,
    this.onMap,
    this.onPause, {
    super.key,
  });
  final Colony game;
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
              height: 52,
              padding: const EdgeInsets.symmetric(horizontal: 16),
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
                      (Icons.shield_rounded, 'Army', '${game.army}'),
                      (
                        Icons.egg_rounded,
                        'Eggs',
                        '${game.eggs.length}/${game.slots}',
                      ),
                      (Icons.restaurant_rounded, 'Food', '${game.food}'),
                      (Icons.water_drop_rounded, 'Water', '${game.water}'),
                      (Icons.emoji_events_rounded, 'Wins', '${game.victories}'),
                    ])
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 7),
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
                                size: 24,
                              ),
                              const SizedBox(width: 5),
                              if (wide) Text('$title ', style: label(16, mint)),
                              Text(value, style: label(19)),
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
        const SizedBox(width: 12),
        GameButton(
          '$speed×',
          onSpeed,
          height: 48,
          width: 62,
          hint: 'Change speed',
          primary: speed > 1,
        ),
        const SizedBox(width: 10),
        GameButton(
          wide ? 'Map' : '',
          onMap,
          height: 48,
          width: wide ? 112 : 48,
          hint: 'World map',
          icon: Icons.map_rounded,
        ),
        const SizedBox(width: 10),
        ToolButton(Icons.pause_rounded, 'Pause', onPause, size: 48),
      ],
    );
  }
}

enum ActionKey {
  queen,
  add,
  all,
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
    super.key,
  });
  final Colony game;
  final Selection selection;
  final Order order;
  final ValueChanged<ActionKey> onAction;

  @override
  Widget build(BuildContext context) {
    final ants = selection.ants;
    final width = MediaQuery.sizeOf(context).width;
    final size = ((width - 120) / 12).clamp(46.0, 56.0);
    final queen = ants.contains(game.queen);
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
                    child: Text('$count', style: label(13)),
                  ),
                ),
              ),
            ),
        ],
      );
    }

    Widget picture(PictureKind key) =>
        CustomPaint(size: const Size.square(34), painter: ActionPicture(key));
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 6),
          decoration: BoxDecoration(
            color: const Color(0xe8082018),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            _hint(),
            style: label(width < 720 ? 14 : 16),
            textAlign: TextAlign.center,
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 12,
          children: [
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
            button(ActionKey.all, 'Select all', icon: Icons.select_all_rounded),
            if (active) ...[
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
              if (queen)
                button(
                  ActionKey.lay,
                  'Lay egg',
                  icon: Icons.egg_rounded,
                  enabled: game.canLay,
                  highlight: game.canLay,
                  count: game.ready > game.tick
                      ? game.seconds(game.ready)
                      : null,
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
                highlight: game.bug != null,
              ),
              button(
                ActionKey.shoot,
                'Toxic shot',
                icon: Icons.science_rounded,
                highlight: order == Order.aim,
                enabled: game.venomReady <= game.tick,
                count: game.venomReady > game.tick
                    ? game.seconds(game.venomReady)
                    : null,
              ),
            ],
          ],
        ),
      ],
    );
  }

  String _hint() {
    switch (order) {
      case Order.move:
        return 'Tap the surface or an open chamber.';
      case Order.dig:
        return 'Choose + to dig. A red ! means a cave-in.';
      case Order.carry:
        return 'Choose a chamber with an arrow.';
      case Order.aim:
        return 'Tap a target or drag and release to fire.';
      case Order.select:
        break;
    }
    if (selection.adding) {
      return 'Tap ants to add or remove them. Drag to include a group.';
    }
    if (selection.ants.isEmpty) {
      return 'Tap an ant or drag a box around a group.';
    }
    if (game.tick < game.messageUntil) return game.message;
    if (game.slots == 0) {
      return game.digging.first > 0
          ? 'Digging your first chamber…'
          : 'Dig a chamber under the queen.';
    }
    if (game.complete) {
      return 'Colony complete! Keep exploring and defending your nest.';
    }
    if (!game.fed) {
      return game.food == 0
          ? 'Bring berries to the queen.'
          : 'Bring water to the queen.';
    }
    if (game.attacking) {
      return '${game.bug!.name}  •  ${game.inReach} of ${game.bug!.kind.minimum} ants in reach';
    }
    if (game.laid == 0) {
      return 'Your nest is ready. Select the queen and lay an egg!';
    }
    if (!game.hasRoom) {
      return 'Dig another chamber or wait for an egg to hatch.';
    }
    if (selection.ants.length == 1) {
      final ant = selection.ants.first;
      final job = ant.job;
      if (job != null) {
        final action = switch (job.duty) {
          Duty.move => 'Moving',
          Duty.food => 'Fetching food',
          Duty.water => 'Fetching water',
          Duty.dig => 'Digging',
          Duty.carry => 'Moving an egg',
          Duty.attack => 'Hunting',
        };
        return '${ant.caste.name} #${ant.id}  •  $action${job.manual ? "" : "  •  Auto"}';
      }
    }
    return '${selection.ants.length} selected   •   ${game.ants.length - 1} of ${Colony.goal} ants hatched';
  }
}

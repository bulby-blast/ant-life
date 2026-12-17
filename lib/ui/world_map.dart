import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../art/camera.dart';
import '../art/nest_scene.dart';
import '../game/colony.dart';
import '../game/nest.dart';
import 'controls.dart';

/// A high camera over the same meadow as the walking view.
class WorldMap extends StatefulWidget {
  const WorldMap(this.game, {required this.onScout, super.key});
  final ValueChanged<Rival> onScout;
  final Colony game;
  @override
  State<WorldMap> createState() => _WorldMapState();
}

class _WorldMapState extends State<WorldMap> {
  bool listing = false;

  Widget _colonies(Colony game) => Container(
    color: ink,
    child: Column(
      children: [
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            GameButton(
              'Map',
              () => setState(() => listing = false),
              width: 112,
              icon: Icons.map_rounded,
            ),
            Text('${game.rivals.length} colonies', style: label(23, gold)),
            ToolButton(
              Icons.close_rounded,
              'Back to game',
              () => Navigator.pop(context),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: game.rivals.length,
            itemBuilder: (context, i) {
              final nest = game.rivals[i];
              return Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 780),
                  child: Container(
                    decoration: panel(radius: 16),
                    padding: const EdgeInsets.all(12),
                    margin: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(nest.name, style: label(20)),
                              Text(
                                nest.captured
                                    ? 'Part of your colony'
                                    : '${nest.population} ants  •  ${nest.eggs} eggs  •  ${nest.tunnels.length} rooms',
                                style: label(15, mint),
                              ),
                            ],
                          ),
                        ),
                        if (!nest.captured) ...[
                          GameButton(
                            'Watch',
                            () {
                              widget.onScout(nest);
                              Navigator.pop(context);
                            },
                            width: 97,
                            height: 44,
                            hint: 'Watch ${nest.name}',
                          ),
                          const SizedBox(width: 8),
                        ],
                        GameButton(
                          nest.captured ? 'Visit' : 'Raid',
                          () => Navigator.pop(context, nest),
                          primary: !nest.captured,
                          width: 85,
                          height: 44,
                          hint: 'Choose ${nest.name}',
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    ),
  );

  late Spot focus = widget.game.queen.room < 0 ? widget.game.queen.at : surface;
  @override
  Widget build(BuildContext context) {
    final game = widget.game;
    return Scaffold(
      body: SafeArea(
        child: listing
            ? _colonies(game)
            : LayoutBuilder(
                builder: (context, box) {
                  final cam = Camera(box.biggest, focus, 0, pi / 2, 1570);
                  final home = cam.screen(surface);
                  return Stack(
                    fit: StackFit.expand,
                    children: [
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onPanUpdate: (d) => setState(() {
                          final k = cam.distance / cam.focal;
                          focus = ground(
                            focus.x - d.delta.dx * k,
                            focus.z + d.delta.dy * k,
                          );
                        }),
                        child: WorldView(
                          painter: NestScene(
                            game,
                            {game.queen},
                            Order.select,
                            null,
                            null,
                            cam,
                          ),
                        ),
                      ),
                      for (final nest in game.rivals)
                        Positioned(
                          left: cam.screen(nest.at).dx - 74,
                          top: cam.screen(nest.at).dy - 23,
                          child: GameButton(
                            nest.captured
                                ? 'Visit ${nest.name}'
                                : 'Raid ${nest.name}',
                            () => Navigator.pop(context, nest),
                            icon: nest.captured
                                ? Icons.hive_rounded
                                : Icons.flag_rounded,
                            primary: !nest.captured,
                            width: 148,
                            height: 46,
                          ),
                        ),
                      Positioned(
                        left: home.dx - 90,
                        top: home.dy - 58,
                        width: 180,
                        child: IgnorePointer(
                          child: Column(
                            children: [
                              DecoratedBox(
                                decoration: panel(),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 5,
                                    horizontal: 12,
                                  ),
                                  child: Text(
                                    '${game.name}’s colony',
                                    style: label(15),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ),
                              const Icon(
                                Icons.location_on_rounded,
                                color: gold,
                                size: 30,
                              ),
                            ],
                          ),
                        ),
                      ),
                      Positioned(
                        top: 18,
                        left: 18,
                        child: GameButton(
                          'Nest',
                          () => Navigator.pop(context),
                          width: 115,
                          height: 48,
                          icon: Icons.arrow_back_rounded,
                        ),
                      ),
                      Positioned(
                        top: 18,
                        right: 84,
                        child: GameButton(
                          'Colonies',
                          () => setState(() => listing = true),
                          width: 132,
                          height: 48,
                          icon: Icons.list_rounded,
                        ),
                      ),
                      Positioned(
                        top: 18,
                        right: 18,
                        child: ToolButton(
                          Icons.home_rounded,
                          'Find colony',
                          () => setState(() => focus = surface),
                        ),
                      ),
                      Align(
                        alignment: const Alignment(0, .93),
                        child: IgnorePointer(
                          child: DecoratedBox(
                            decoration: panel(),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                vertical: 10,
                                horizontal: 18,
                              ),
                              child: Text(
                                'Drag to explore   •   Tap a nest to raid or visit',
                                style: label(17),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
      ),
    );
  }
}

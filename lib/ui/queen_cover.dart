import 'package:material_ui/material_ui.dart';

import '../art/insects.dart';
import '../game/nest.dart';
import 'controls.dart';

/// Tap anywhere on the portrait to reopen the colony.
class QueenCover extends StatelessWidget {
  const QueenCover({
    required this.species,
    required this.name,
    required this.onPlay,
    super.key,
  });

  final Species species;
  final String? name;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context) {
    final mode = name == null ? '2D' : '3D';
    return Semantics(
      label: 'Resume ${name ?? species.title} in $mode',
      button: true,
      excludeSemantics: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onPlay,
          customBorder: const CircleBorder(),
          child: FittedBox(
            child: Container(
              width: 440,
              height: 440,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: gold, width: 4),
                gradient: const RadialGradient(
                  center: Alignment(-.18, -.28),
                  radius: .68,
                  colors: [
                    Color(0xfffff9bb),
                    Color(0xffbada60),
                    Color(0xff528830),
                    spruce,
                  ],
                  stops: [0, .54, .82, 1],
                ),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0xaa061a10),
                    blurRadius: 24,
                    offset: Offset(0, 12),
                  ),
                ],
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Positioned.fill(
                    child: Container(
                      margin: const EdgeInsets.all(7),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: cream, width: 1.5),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 43,
                    child: Text('LAST PLAYED  •  $mode', style: label(18, ink)),
                  ),
                  Positioned(
                    top: 71,
                    child: CustomPaint(
                      size: const Size(392, 215),
                      painter: QueenPortrait(species, closeUp: true),
                    ),
                  ),
                  Positioned(
                    bottom: 48,
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(24, 11, 32, 11),
                      decoration: panel(radius: 50)
                          .copyWith(border: Border.all(color: gold, width: 2)),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.play_circle_fill_rounded,
                            color: gold,
                            size: 52,
                          ),
                          const SizedBox(width: 12),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 208),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  name ?? 'Play 2D',
                                  style: label(28),
                                  overflow: TextOverflow.ellipsis,
                                ),
                                Text(species.title, style: label(21, mint)),
                              ],
                            ),
                          ),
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
    );
  }
}

import 'package:material_ui/material_ui.dart';

import '../game/colony.dart';
import 'controls.dart';

class PausePanel extends StatelessWidget {
  const PausePanel(
    this.game, {
    required this.canSave,
    required this.celebrate,
    super.key,
  });
  final Colony game;
  final bool canSave;
  final bool celebrate;

  @override
  Widget build(
    BuildContext context,
  ) => GamePanel(celebrate ? '25 ants hatched!' : 'Game paused', [
    if (celebrate) ...[
      const Icon(Icons.emoji_events_rounded, color: gold, size: 80),
      Text(
        '${game.workers} workers  •  ${game.army} army ants  •  ${game.victories} wins',
        style: label(18, gold),
        textAlign: TextAlign.center,
      ),
      const SizedBox(height: 16),
    ],
    Text('${game.name}  •  ${game.species.title}', style: label(19, mint)),
    const SizedBox(height: 10),
    Text(
      '${game.hatched} hatched  •  ${game.queens.length} queens',
      style: label(21),
    ),
    const SizedBox(height: 22),
    GameButton(
      'Resume',
      () => Navigator.pop(context, false),
      primary: true,
      icon: Icons.play_arrow_rounded,
    ),
    const SizedBox(height: 14),
    StatefulBuilder(
      builder: (context, update) => GameButton(
        game.autoLay ? 'Auto eggs on' : 'Auto eggs off',
        () => update(() => game.autoLay = !game.autoLay),
        icon: game.autoLay ? Icons.check_circle_rounded : Icons.circle_outlined,
      ),
    ),
    const SizedBox(height: 14),
    GameButton(
      'How to play',
      () => guide(context),
      icon: Icons.menu_book_rounded,
    ),
    const SizedBox(height: 14),
    GameButton(
      'Main menu',
      () => Navigator.pop(context, true),
      icon: Icons.home_rounded,
    ),
    const SizedBox(height: 20),
    Text(
      canSave
          ? 'Autosave on this device'
          : 'Storage unavailable. Keep this tab open.',
      style: label(15, mint),
    ),
  ]);
}

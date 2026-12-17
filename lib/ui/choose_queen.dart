import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../art/insects.dart';
import '../game/colony.dart';
import '../game/nest.dart';
import 'controls.dart';

class ChooseQueen extends StatefulWidget {
  const ChooseQueen({required this.replace, super.key});
  final bool replace;
  @override
  State<ChooseQueen> createState() => _ChooseQueenState();
}

class _ChooseQueenState extends State<ChooseQueen> {
  final name = TextEditingController();
  Species selected = Species.weaver;

  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GamePanel('Choose your queen', [
    TextField(
      controller: name,
      maxLength: 16,
      style: label(18),
      decoration: InputDecoration(
        hintText: 'Player name',
        hintStyle: label(17, mint),
        filled: true,
        fillColor: ink,
        prefixIcon: const Icon(Icons.person_rounded, color: mint),
        counterText: '',
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
      ),
    ),
    const SizedBox(height: 20),
    Row(
      children: [
        for (final type in Species.values)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: Semantics(
                button: true,
                selected: selected == type,
                child: MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                    onTap: () => setState(() => selected = type),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                        color: selected == type ? const Color(0xff336148) : ink,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: selected == type
                              ? gold
                              : const Color(0xff547962),
                          width: 2,
                        ),
                      ),
                      child: Column(
                        children: [
                          AspectRatio(
                            aspectRatio: 1.45,
                            child: CustomPaint(painter: QueenPortrait(type)),
                          ),
                          const SizedBox(height: 8),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              type.title,
                              style: label(17, selected == type ? gold : cream),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
    const SizedBox(height: 14),
    Text(
      '${selected.title}  •  ${selected.description}',
      style: label(16, mint),
      textAlign: TextAlign.center,
    ),
    if (widget.replace)
      Padding(
        padding: const EdgeInsets.only(top: 14),
        child: Text(
          'Starting over replaces your saved colony.',
          textAlign: TextAlign.center,
          style: label(16, gold),
        ),
      ),
    const SizedBox(height: 22),
    GameButton(
      widget.replace ? 'Start over' : 'Start colony',
      () {
        final player = name.text.trim();
        Navigator.pop(
          context,
          Colony(
            player.isEmpty ? 'Explorer' : player,
            selected,
            Random().nextInt(999999),
          ),
        );
      },
      primary: true,
      icon: Icons.play_arrow_rounded,
    ),
  ]);
}

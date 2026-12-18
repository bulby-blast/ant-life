import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../art/insects.dart';
import '../game/colony.dart';
import '../game/nest.dart';
import 'controls.dart';

class ChooseQueen extends StatefulWidget {
  const ChooseQueen({required this.replace, this.favourite, super.key});
  final bool replace;
  final Species? favourite;
  @override
  State<ChooseQueen> createState() => _ChooseQueenState();
}

class _ChooseQueenState extends State<ChooseQueen> {
  final name = TextEditingController();
  final search = TextEditingController();
  late final first = widget.favourite ?? Species.weaver;
  late Species? selected = first;

  @override
  void dispose() {
    name.dispose();
    search.dispose();
    super.dispose();
  }

  void choose(Species type) {
    FocusScope.of(context).unfocus();
    search.clear();
    setState(() => selected = type);
  }

  InputDecoration field(String hint, IconData icon, {Widget? clear}) =>
      InputDecoration(
        hintText: hint,
        hintStyle: label(16, mint),
        filled: true,
        fillColor: ink,
        prefixIcon: Icon(icon, color: mint),
        suffixIcon: clear,
        counterText: '',
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
      );

  Widget card(Species type) {
    final active = selected == type;
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        child: Semantics(
          button: true,
          selected: active,
          child: InkWell(
            onTap: () => choose(type),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
              decoration: BoxDecoration(
                color: active ? const Color(0xff38634b) : ink,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: active ? gold : const Color(0xff547962),
                  width: 2,
                ),
              ),
              child: Column(
                children: [
                  AspectRatio(
                    aspectRatio: 1.95,
                    child: CustomPaint(painter: QueenPortrait(type)),
                  ),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      type.title,
                      style: label(17, active ? gold : cream),
                    ),
                  ),
                  if (widget.favourite != null)
                    SizedBox(
                      height: 19,
                      child: type == widget.favourite
                          ? FittedBox(
                              child: Text(
                                '★ Most played',
                                style: label(13, gold),
                              ),
                            )
                          : null,
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final type = selected;
    return GamePanel('Choose your queen', [
      TextField(
        controller: name,
        maxLength: 16,
        textInputAction: TextInputAction.next,
        style: label(18),
        decoration: field('Ant name (shown to players)', Icons.person_rounded),
      ),
      const SizedBox(height: 10),
      TextField(
        controller: search,
        autocorrect: false,
        style: label(18),
        decoration: field(
          'Species · ${type?.title ?? 'type a name'}',
          Icons.search_rounded,
          clear: search.text.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Clear species',
                  icon: const Icon(Icons.clear_rounded),
                  onPressed: () => choose(first),
                ),
        ),
        onChanged: (text) => setState(() {
          selected = text.trim().isEmpty ? first : Species.match(text);
        }),
      ),
      const SizedBox(height: 12),
      Row(
        children: [
          card(first),
          for (final other in Species.values)
            if (other != first) card(other),
        ],
      ),
      const SizedBox(height: 8),
      if (type == null)
        SizedBox(
          height: 98,
          child: Center(
            child: Text(
              'No match yet. Type more or tap one of the three ants.',
              style: label(16, gold),
              textAlign: TextAlign.center,
            ),
          ),
        )
      else
        Row(
          children: [
            Expanded(
              flex: 4,
              child: SizedBox(
                height: 98,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(24),
                    gradient: const RadialGradient(
                      radius: 1.1,
                      colors: [Color(0xffe2ed95), Color(0xff689842)],
                    ),
                  ),
                  child: CustomPaint(
                    painter: QueenPortrait(type, closeUp: true),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 6,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    type.scientificName,
                    style: label(
                      17,
                      gold,
                    ).copyWith(fontStyle: FontStyle.italic),
                  ),
                  Text(type.description, style: label(16, mint)),
                ],
              ),
            ),
          ],
        ),
      if (widget.replace)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Text(
            'Starting over replaces your saved colony.',
            textAlign: TextAlign.center,
            style: label(16, gold),
          ),
        ),
      const SizedBox(height: 10),
      GameButton(
        widget.replace ? 'Start over' : 'Start colony',
        type == null
            ? null
            : () {
                final player = name.text.trim();
                Navigator.pop(
                  context,
                  Colony(
                    player.isEmpty ? 'Explorer' : player,
                    type,
                    Random().nextInt(999999),
                  ),
                );
              },
        primary: true,
        icon: Icons.play_arrow_rounded,
      ),
    ]);
  }
}

import 'package:material_ui/material_ui.dart';

const spruce = Color(0xff10392f);
const ink = Color(0xff06231e);
const cream = Color(0xfffff4cc);
const gold = Color(0xffffd45b);
const mint = Color(0xffb4e4ac);

TextStyle label(double size, [Color color = cream]) => TextStyle(
  fontSize: size,
  color: color,
  fontWeight: FontWeight.w900,
  height: 1.18,
);

BoxDecoration panel({double radius = 24}) => BoxDecoration(
  gradient: const LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xfc19493b), Color(0xfc092c26)],
  ),
  borderRadius: BorderRadius.circular(radius),
  border: Border.all(color: const Color(0xff85ad72), width: 1.6),
  boxShadow: const [
    BoxShadow(color: Color(0x75040e08), offset: Offset(0, 5), blurRadius: 9),
  ],
);

class GameButton extends StatefulWidget {
  const GameButton(
    this.text,
    this.onTap, {
    this.icon,
    this.primary = false,
    this.height = 54,
    this.width,
    this.hint,
    this.glyph,
    super.key,
  });
  final String text;
  final VoidCallback? onTap;
  final IconData? icon;
  final bool primary;
  final double height;
  final double? width;
  final String? hint;
  final Widget? glyph;
  @override
  State<GameButton> createState() => _GameButtonState();
}

class _GameButtonState extends State<GameButton> {
  bool hover = false;
  bool pressed = false;
  @override
  Widget build(BuildContext context) {
    final active = widget.onTap != null;
    final bright = widget.primary;
    final fg = bright ? const Color(0xff48260c) : cream;
    final height = widget.height;
    final radius = BorderRadius.circular(height * .44);
    final content = AnimatedContainer(
      duration: const Duration(milliseconds: 90),
      transform: Matrix4.translationValues(
        0,
        pressed
            ? 3
            : hover
            ? -2
            : 0,
        0,
      ),
      width: widget.width,
      height: height,
      padding: EdgeInsets.symmetric(horizontal: widget.text.isEmpty ? 0 : 10),
      decoration: BoxDecoration(
        borderRadius: radius,
        border: Border.all(
          color: bright ? const Color(0xffffed99) : const Color(0xff99c388),
          width: 2,
        ),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: bright
              ? [
                  const Color(0xfffff495),
                  hover ? const Color(0xffffe974) : const Color(0xffffd451),
                  const Color(0xffffae25),
                ]
              : [
                  const Color(0xff438357),
                  hover ? const Color(0xff377357) : const Color(0xff215942),
                  const Color(0xff123f32),
                ],
          stops: const [0, .26, 1],
        ),
        boxShadow: [
          BoxShadow(
            offset: Offset(0, pressed ? 1 : 4),
            color: bright ? const Color(0xffaa550d) : const Color(0xff08231c),
          ),
          const BoxShadow(
            blurRadius: 7,
            offset: Offset(0, 6),
            color: Color(0x65040e06),
          ),
        ],
      ),
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.glyph != null) widget.glyph!,
              if (widget.icon != null)
                Icon(widget.icon, color: fg, size: height * .50),
              if ((widget.icon != null || widget.glyph != null) &&
                  widget.text.isNotEmpty)
                const SizedBox(width: 8),
              if (widget.text.isNotEmpty)
                Text(widget.text, style: label(height * .405, fg)),
            ],
          ),
        ),
      ),
    );
    final button = Semantics(
      button: true,
      enabled: active,
      label: widget.hint,
      child: MouseRegion(
        cursor: active ? SystemMouseCursors.click : SystemMouseCursors.basic,
        onEnter: (_) => setState(() => hover = true),
        onExit: (_) => setState(() => hover = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          onTapDown: active ? (_) => setState(() => pressed = true) : null,
          onTapUp: (_) => setState(() => pressed = false),
          onTapCancel: () => setState(() => pressed = false),
          child: active ? content : Opacity(opacity: .55, child: content),
        ),
      ),
    );
    return widget.hint == null
        ? button
        : Tooltip(message: widget.hint, child: button);
  }
}

class ToolButton extends StatelessWidget {
  const ToolButton(
    this.icon,
    this.hint,
    this.onTap, {
    this.size = 50,
    super.key,
  });
  final IconData icon;
  final String hint;
  final VoidCallback onTap;
  final double size;
  @override
  Widget build(BuildContext context) =>
      GameButton('', onTap, icon: icon, hint: hint, height: size, width: size);
}

class GamePanel extends StatelessWidget {
  const GamePanel(this.title, this.children, {this.width = 520, super.key});
  final String title;
  final List<Widget> children;
  final double width;
  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.all(16),
      child: Container(
        width: width,
        decoration: panel(),
        padding: const EdgeInsets.all(22),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(child: Text(title, style: label(27, gold))),
                  ToolButton(
                    Icons.close_rounded,
                    'Close',
                    () => Navigator.pop(context),
                    size: 44,
                  ),
                ],
              ),
              const SizedBox(height: 20),
              ...children,
              const SizedBox(height: 6),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> guide(BuildContext context) => showDialog<void>(
  context: context,
  builder: (context) => GamePanel('How to play', [
    for (final (icon, title, body) in [
      (
        Icons.construction_rounded,
        'Dig your nest',
        'Tap the shovel. Next time, pick a + to dig or widen a chamber. A red ! means a cave-in.',
      ),
      (
        Icons.egg_rounded,
        'Raise 25 ants',
        'Tap the crown, then the egg. Each egg costs one food and one water. Wait 10 seconds to lay again and 20 for hatching.',
      ),
      (
        Icons.pest_control_rounded,
        'Give orders',
        'Tap an ant or drag a box. To add ants, tap the group + button or hold Ctrl. The pin sends them to the surface or a room. Hover or hold for hints.',
      ),
      (
        Icons.autorenew_rounded,
        'Let ants help',
        'When an order ends, ants fetch berries and water, dig and move eggs. Tap the circle arrows to end an order early.',
      ),
      (
        Icons.shield_rounded,
        'Defend the surface',
        'The sword or Space sends your team. Check the count above the bug. Cockroaches need ten ants! Red means it bites. Tap the flask to aim a shot.',
      ),
      (
        Icons.map_rounded,
        'Explore',
        'Drag the map to explore. Tap the home button to find your colony. Use pause to save and leave.',
      ),
    ])
      Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: mint, size: 28),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: label(19)),
                  Text(
                    body,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      height: 1.35,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    GameButton(
      'Got it',
      () => Navigator.pop(context),
      primary: true,
      width: 200,
    ),
  ]),
);

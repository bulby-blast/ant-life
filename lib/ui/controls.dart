import 'package:material_ui/material_ui.dart';

import '../game/colony.dart';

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
        'Explore the forest',
        'Tap Tools or press T to show the actions. Tap the ground to hide them. Select an ant and press 1 or tap Ant eyes to see from its face. Drag to look around. Press 1 again to zoom out. Use the joystick, WASD or arrows inside your nest. Point the gold arrow at dirt and press Space or tap Tunnel once. Your ant tosses 10 grains and stops. Press once per scoop. Eight scoops finish a new tunnel.',
      ),
      (
        Icons.groups_rounded,
        'Meet other players',
        'In a Wi-Fi game, tap the online count. Tap Friend beside a nickname. If they say Yes, any two ant types can team up. Dig your first chamber, then tap Meet to walk to the meeting chamber. Dig four scoops each to earn food and water together.',
      ),
      (
        Icons.arrow_downward_rounded,
        'Dig up or down',
        'Tap Shift to dig straight down or Enter to dig straight up. For one diagonal scoop, tap ↓ twice for left or ↑ twice for right, then press Shift or Enter. You can also tap the angled arrows.',
      ),
      (
        Icons.shield_rounded,
        'Build a wall',
        'Face an open passage and press Space or tap Wall. To let ants through again, face the wall and press Space or tap Dig wall.',
      ),
      (
        Icons.egg_rounded,
        'Grow your colony',
        'Tap the egg or let a queen rest in a chamber for ${Colony.idleEggSeconds} game seconds. Each queen waits ${Colony.rechargeSeconds} seconds between eggs. Eggs hatch after ${Colony.hatchSeconds} seconds. Change Auto eggs in Pause. A queen hatches every 5 to 10 eggs. Tap the crown to switch queens.',
      ),
      (
        Icons.pest_control_rounded,
        'Give orders',
        'Tap an ant. Use group + or Shift and drag a box to select a team. Tap Deselect or press X to let them finish their orders on their own.',
      ),
      (
        Icons.arrow_forward_rounded,
        'Explore in 3D',
        'Drag to look around. Pinch or scroll to zoom. Walk with the joystick, WASD or arrow keys, or tap the ground. Tap the house or press Home to send your selected ants back to the nest.',
      ),
      (
        Icons.autorenew_rounded,
        'Let ants help',
        'When an order ends, ants fetch berries and water, dig and move eggs. Tap the circle arrows to end an order early.',
      ),
      (
        Icons.favorite_rounded,
        'Lives and damage',
        'Workers have 10 lives, soldiers have 20 and queens have 30. Each bite takes 4. Acid takes 1 straight away and 1 each second for 5 seconds. At zero, your ant rests for 10 seconds and returns home with full lives.',
      ),
      (
        Icons.shield_rounded,
        'Defend the surface',
        'Your ants bite nearby guards automatically. Choose the sword (E) to chase a target or Acid (F) to shoot. Then tap a bug, a red ant, a red flag or a purple pod. Tap the same button again to cancel.',
      ),
      (
        Icons.flag_rounded,
        'Watch the red ring',
        'Rivals dig their own tunnels. Each new room makes their guards spot you farther away, up to five upgrades. Step inside the ring and they chase you. Run out or spray them with acid.',
      ),
      (
        Icons.travel_explore_rounded,
        'Walk inside a rival nest',
        'Tap Visit Clover or pick Visit on the Colonies map. Your scout walks to the queen. Drag to look around and tap the ground to walk. Find queen guides you back. Leave returns you to your ants.',
      ),
      (
        Icons.map_rounded,
        'Spy on a nursery',
        'Open Map, choose Colonies and tap Watch to see a rival queen. Her eggs hatch in one minute. Some of the new ants will tunnel into your nest!',
      ),
      (
        Icons.shield_rounded,
        'Stop a tunnel raid',
        'Select a team and tap Defend to go to the red ring. Ants fight up close. Try an army ant, a pair of workers or a spray of acid. A wall blocks the raiders too.',
      ),
      (
        Icons.flag_rounded,
        'Win a rival nest',
        'Select your ants, open Map and tap Raid. Win their queen and workers. Tap the green arrow to finish digging the connection or let the workers do it.',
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

class Joystick extends StatelessWidget {
  const Joystick(this.stick, this.onChange, {super.key});

  final Offset stick;
  final ValueChanged<Offset> onChange;

  @override
  Widget build(BuildContext context) {
    void steer(Offset p) {
      final d = (p - const Offset(36, 36)) / 23;
      onChange(d.distance > 1 ? d / d.distance : d);
    }

    return Semantics(
      label: 'Walk',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onPanDown: (event) => steer(event.localPosition),
        onPanStart: (event) => steer(event.localPosition),
        onPanUpdate: (event) => steer(event.localPosition),
        onPanCancel: () => onChange(Offset.zero),
        onPanEnd: (_) => onChange(Offset.zero),
        child: Container(
          width: 72,
          height: 72,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: const Color(0x800e3324),
            border: Border.all(color: const Color(0xaafff5cb), width: 2),
          ),
          alignment: Alignment.center,
          child: Transform.translate(
            offset: stick * 22,
            child: Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xe3fff1bf),
                border: Border.all(color: Colors.white, width: 2),
              ),
              child: const Icon(
                Icons.open_with_rounded,
                color: spruce,
                size: 20,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

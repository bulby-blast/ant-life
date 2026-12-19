import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../art/pollen.dart';
import '../game/colony.dart';
import '../services/device.dart';
import '../services/install.dart';
import 'choose_queen.dart';
import 'controls.dart';
import 'play.dart';
import 'queen_cover.dart';

class Menu extends StatefulWidget {
  const Menu({required this.device, super.key});
  final Device device;
  @override
  State<Menu> createState() => _MenuState();
}

class _MenuState extends State<Menu> with SingleTickerProviderStateMixin {
  late final motion = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 14),
  )..repeat();
  late final Timer timer;
  bool splash = true;
  bool deleting = false;
  Device get device => widget.device;

  @override
  void initState() {
    super.initState();
    timer = Timer(const Duration(seconds: 3), skip);
  }

  void skip() {
    timer.cancel();
    setState(() => splash = false);
  }

  @override
  void dispose() {
    timer.cancel();
    motion.dispose();
    device.dispose();
    super.dispose();
  }

  Future<void> install() async {
    final prompted = await requestInstall();
    if (!mounted) return;
    setState(() {});
    if (prompted || !showInstall) return;
    await showDialog<void>(
      context: context,
      builder: (_) => GamePanel('Install Ant Life', [
        Text(
          'Open your browser menu or Share. Look for Install app or Add to Home Screen.',
          style: label(19),
        ),
        const SizedBox(height: 14),
        Text(
          'If you don’t see either option, bookmark this page to play again. Your colony saves in this browser on this device.',
          style: label(17, mint),
        ),
      ]),
    );
  }

  Future<void> deleteColony(Colony colony) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => GamePanel('Delete colony?', [
        Text(
          '${colony.name}  •  ${colony.species.title}',
          style: label(21, mint),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 12),
        Text(
          'You’ll lose all progress for this colony on this device. You can’t undo this.',
          style: label(18),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 22),
        GameButton(
          'Keep colony',
          () => Navigator.pop(context, false),
          primary: true,
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xffa33129),
            foregroundColor: cream,
            minimumSize: const Size(180, 48),
          ),
          onPressed: () => Navigator.pop(context, true),
          icon: const Icon(Icons.delete_outline_rounded),
          label: Text('Delete forever', style: label(18)),
        ),
      ]),
    );
    if (confirmed != true || !mounted) return;
    setState(() => deleting = true);
    final deleted = await device.deleteColony(colony);
    if (!mounted) return;
    setState(() => deleting = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          deleted
              ? '${colony.name} deleted.'
              : 'Couldn’t delete ${colony.name}. Your colony is still here.',
        ),
      ),
    );
  }

  Future<void> start([Colony? resume]) async {
    unawaited(device.play());
    final colony =
        resume ??
        await showDialog<Colony>(
          context: context,
          builder: (_) => ChooseQueen(
            replace: device.saved != null,
            favourite: device.favourite,
          ),
        );
    if (colony == null || !mounted) return;
    unawaited(device.enterColony(colony));
    unawaited(device.play('hatch'));
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => Play(colony: colony, device: device),
      ),
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final portrait = size.width < size.height * .95;
    final saved = device.saved;
    final stacked = portrait && saved != null;
    final diameter = portrait
        ? min(size.width * .76, size.height * .36)
        : min(size.width * .43, size.height * .72);
    final width = min(
      size.width * (portrait ? .86 : .42),
      size.height *
          (stacked
              ? .41
              : portrait
              ? .65
              : .86),
    );
    final h = (width * .124).clamp(46.0, 72.0);
    final space = (width * .038).clamp(12.0, 24.0);
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          if (saved != null)
            // Only use the forest half when the saved queen takes centre stage.
            FittedBox(
              fit: BoxFit.cover,
              clipBehavior: Clip.hardEdge,
              child: ClipRect(
                child: Align(
                  alignment: Alignment.centerLeft,
                  widthFactor: .5,
                  child: Image.asset('assets/forest.png'),
                ),
              ),
            )
          else
            Image.asset(
              'assets/forest.png',
              fit: BoxFit.cover,
              alignment: portrait
                  ? const Alignment(.65, -.7)
                  : Alignment.center,
            ),
          if (portrait)
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.transparent, Color(0xee04291f)],
                  stops: [.25, .8],
                ),
              ),
            ),
          if (device.particles)
            IgnorePointer(child: CustomPaint(painter: Pollen(motion))),
          SafeArea(
            child: Stack(
              children: [
                if (saved != null)
                  Positioned(
                    top: portrait ? 78 : max(76, (size.height - diameter) * .5),
                    left: portrait
                        ? (size.width - diameter) / 2
                        : size.width * .735 - diameter / 2,
                    width: diameter,
                    height: diameter,
                    child: QueenCover(
                      species: saved.species,
                      name: saved.name,
                      onPlay: () {
                        if (splash) skip();
                        start(saved);
                      },
                    ),
                  ),
                Positioned.fill(
                  top: stacked ? diameter + 78 : 0,
                  child: Align(
                    alignment: stacked
                        ? Alignment.center
                        : portrait
                        ? const Alignment(0, .86)
                        : const Alignment(-.78, -.08),
                    child: SizedBox(
                      width: width,
                      child: SingleChildScrollView(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            TweenAnimationBuilder<double>(
                              tween: Tween(begin: 0, end: 1),
                              curve: Curves.easeOutBack,
                              duration: const Duration(milliseconds: 950),
                              child: Image.asset(
                                'assets/title.png',
                                width: width,
                                height: width * .50,
                              ),
                              builder: (_, value, child) =>
                                  Transform.scale(scale: value, child: child),
                            ),
                            SizedBox(height: space * .7),
                            if (splash) ...[
                              SizedBox(height: h * .55),
                              GameButton(
                                'Continue',
                                skip,
                                icon: Icons.fast_forward_rounded,
                                width: width * .61,
                                height: h * .9,
                                primary: true,
                              ),
                              SizedBox(height: h * .55),
                            ] else ...[
                              GameButton(
                                saved == null ? 'Play' : 'Continue',
                                () => start(saved),
                                icon: Icons.play_arrow_rounded,
                                primary: true,
                                width: width * .63,
                                height: h,
                              ),
                              SizedBox(height: space),
                              if (saved != null) ...[
                                GameButton(
                                  'New colony',
                                  start,
                                  icon: Icons.add_rounded,
                                  width: width * .63,
                                  height: h * .84,
                                ),
                                SizedBox(height: space),
                              ],
                              GameButton(
                                'How to play',
                                () => guide(context),
                                icon: Icons.menu_book_rounded,
                                width: width * .63,
                                height: h * .84,
                              ),
                              if (saved != null) ...[
                                SizedBox(height: space),
                                TextButton.icon(
                                  style: TextButton.styleFrom(
                                    backgroundColor: const Color(0xe006231e),
                                    foregroundColor: const Color(0xffffc1ac),
                                    minimumSize: const Size(164, 48),
                                    textStyle: label(16),
                                  ),
                                  onPressed: () => deleteColony(saved),
                                  icon: const Icon(
                                    Icons.delete_outline_rounded,
                                  ),
                                  label: const Text('Delete colony'),
                                ),
                              ],
                            ],
                            const SizedBox(height: 12),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                if (!splash)
                  Positioned(
                    top: 20,
                    right: 22,
                    child: Row(
                      children: [
                        if (showInstall) ...[
                          GameButton(
                            size.width < 440 ? 'Install' : 'Install app',
                            install,
                            hint: 'Install Ant Life',
                            icon: Icons.download_rounded,
                            width: size.width < 440 ? 119 : 165,
                            height: 50,
                          ),
                          const SizedBox(width: 12),
                        ],
                        ToolButton(
                          device.sound
                              ? Icons.volume_up_rounded
                              : Icons.volume_off_rounded,
                          device.sound ? 'Mute' : 'Sound on',
                          () {
                            setState(() => device.sound = !device.sound);
                            unawaited(device.settings());
                            unawaited(device.play());
                          },
                        ),
                        const SizedBox(width: 12),
                        ToolButton(
                          Icons.settings_rounded,
                          'Settings',
                          () async {
                            await showDialog<void>(
                              context: context,
                              builder: (_) => StatefulBuilder(
                                builder: (context, update) =>
                                    GamePanel('Settings', [
                                      for (final sound in [true, false])
                                        SwitchListTile(
                                          title: Text(
                                            sound
                                                ? 'Sound effects'
                                                : 'Floating pollen',
                                            style: label(18),
                                          ),
                                          value: sound
                                              ? device.sound
                                              : device.particles,
                                          onChanged: (value) {
                                            update(() {
                                              if (sound) {
                                                device.sound = value;
                                              } else {
                                                device.particles = value;
                                              }
                                            });
                                            unawaited(device.settings());
                                            unawaited(device.play());
                                          },
                                        ),
                                    ]),
                              ),
                            );
                            if (mounted) setState(() {});
                          },
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          if (deleting) const ModalBarrier(dismissible: false),
        ],
      ),
    );
  }
}

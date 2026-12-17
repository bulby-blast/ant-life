import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../game/colony.dart';
import '../game/nest.dart';
import 'controls.dart';

class WorldMap extends StatefulWidget {
  const WorldMap(this.game, {super.key});
  final Colony game;
  @override
  State<WorldMap> createState() => _WorldMapState();
}

class _WorldMapState extends State<WorldMap> {
  Offset pan = Offset.zero;
  @override
  Widget build(BuildContext context) => Scaffold(
    body: Stack(
      fit: StackFit.expand,
      children: [
        GestureDetector(
          onPanUpdate: (d) => setState(() => pan += d.delta),
          child: CustomPaint(painter: _Terrain(widget.game.seed, pan)),
        ),
        IgnorePointer(
          child: Center(
            child: Transform.translate(
              offset: pan,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.location_on_rounded,
                    color: gold,
                    size: 66,
                    shadows: [Shadow(blurRadius: 6)],
                  ),
                  Container(
                    decoration: panel(),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 8,
                    ),
                    child: Text(
                      '${widget.game.name}’s colony',
                      style: label(20),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              children: [
                Row(
                  children: [
                    GameButton(
                      'Nest',
                      () => Navigator.pop(context),
                      width: 115,
                      height: 48,
                      icon: Icons.arrow_back_rounded,
                    ),
                    const Spacer(),
                    ToolButton(
                      Icons.home_rounded,
                      'Find colony',
                      () => setState(() => pan = Offset.zero),
                    ),
                  ],
                ),
                const Spacer(),
                Container(
                  decoration: panel(),
                  padding: const EdgeInsets.symmetric(
                    vertical: 10,
                    horizontal: 18,
                  ),
                  child: Text(
                    'Drag to explore   •   Seed ${widget.game.seed}',
                    style: label(17),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

class _Terrain extends CustomPainter {
  const _Terrain(this.seed, this.pan);
  final int seed;
  final Offset pan;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawColor(const Color(0xff658c45), BlendMode.src);
    final origin = size.center(pan);
    const step = 145.0;
    final paint = Paint();
    for (
      var x = (-origin.dx / step).floor() - 1;
      x < (size.width - origin.dx) / step + 1;
      x++
    ) {
      for (
        var y = (-origin.dy / step).floor() - 1;
        y < (size.height - origin.dy) / step + 1;
        y++
      ) {
        final p = origin + Offset(x * step, y * step);
        final rand = Random((seed + x * 95 + y * 717) & 0x7fffffff);
        for (var j = 0; j < 42; j++) {
          canvas.drawCircle(
            p + Offset(rand.nextDouble() * step, rand.nextDouble() * step),
            rand.nextDouble() * 12,
            paint
              ..color = j.isEven
                  ? const Color(0x29546733)
                  : const Color(0x23d5e468),
          );
        }
        if (x == 0 && y == 0) continue;
        canvas.save();
        canvas.translate(
          p.dx + rand.nextDouble() * 50 - 25,
          p.dy + rand.nextDouble() * 50 - 25,
        );
        canvas.rotate(rand.nextDouble() * pi);
        canvas.scale(.7 + rand.nextDouble() * .5);
        void oval(
          double w,
          double h,
          int color, {
          double left = 0,
          double top = 0,
        }) {
          canvas.drawOval(
            Rect.fromCenter(center: Offset(left, top), width: w, height: h),
            paint..color = Color(color),
          );
        }

        final feature = landmark(seed, x, y);
        switch (feature) {
          case Landmark.pond:
            oval(136, 95, 0xff51793a);
            oval(124, 84, 0xffc1b86b);
            oval(115, 75, 0xff79cab0);
            oval(100, 60, 0xff459e9b);
            oval(32, 4, 0xffa9debd, top: 17);
            oval(16, 3, 0xffa9debd, top: 11, left: 20);
          case Landmark.rock:
            oval(75, 60, 0xff4e6436);
            oval(68, 50, 0xff868671);
            oval(55, 39, 0xffb7b296, top: -4);
            oval(33, 27, 0xff979584, left: 31, top: 20);
          case Landmark.mushroom:
            oval(70, 68, 0xff4d6a37);
            oval(65, 65, 0xffac432c);
            oval(60, 60, 0xffe36335, top: -2);
            for (var i = 0; i < 5; i++) {
              oval(10, 10, 0xffffecb0, top: 18);
              canvas.rotate(2 * pi / 5);
            }
            oval(15, 14, 0xffffecb0);
          case Landmark.clover:
          case Landmark.flower:
          case Landmark.grass:
            final flower = feature == Landmark.flower;
            final n = flower
                ? 8
                : feature == Landmark.grass
                ? 6
                : 3;
            for (var i = 0; i < n; i++) {
              oval(32, 59, 0xff457739, top: 27);
              oval(
                flower ? 23 : 30,
                52,
                flower ? 0xfffff6cc : 0xff92bd4d,
                top: 25,
              );
              oval(4, 35, flower ? 0xfffbe6a2 : 0xffc4da63, top: 22);
              canvas.rotate(pi * 2 / n);
            }
            oval(30, 30, flower ? 0xffffc640 : 0xff63992e);
        }
        canvas.restore();
      }
    }
  }

  @override
  bool shouldRepaint(_Terrain oldDelegate) =>
      oldDelegate.pan != pan || oldDelegate.seed != seed;
}

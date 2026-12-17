import 'dart:math';

import 'package:material_ui/material_ui.dart';

class Pollen extends CustomPainter {
  Pollen(this.progress) : super(repaint: progress);
  final Animation<double> progress;
  @override
  void paint(Canvas canvas, Size size) {
    final rand = Random(42);
    final phase = progress.value * 2 * pi;
    final brush = Paint();
    for (var i = 0; i < 55; i++) {
      final offset = Offset(
        rand.nextDouble() * size.width + 22 * sin(phase + i),
        rand.nextDouble() * size.height + 36 * sin(phase * 2 + i * 7),
      );
      final r = rand.nextDouble() * 2 + .8;
      final light = (.5 + .42 * sin(phase * 3 + i));
      canvas.drawCircle(
        offset,
        r * 3,
        brush..color = const Color(0xffffbd47).withValues(alpha: light * .16),
      );
      canvas.drawCircle(
        offset,
        r,
        brush..color = const Color(0xffffed9c).withValues(alpha: light),
      );
    }
  }

  @override
  bool shouldRepaint(Pollen oldDelegate) => false;
}

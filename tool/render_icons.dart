import 'dart:io';
import 'dart:ui';

import 'package:ant_life/art/insects.dart';
import 'package:ant_life/game/nest.dart';
import 'package:flutter_test/flutter_test.dart';

/// Run with flutter test tool/render_icons.dart after changing the queen art.
void main() {
  test('Export the queen at each launcher size', () async {
    final paths = {
      'web/favicon.png': 48,
      for (final size in [192, 512]) ...{
        'web/icons/Icon-$size.png': size,
        'web/icons/Icon-maskable-$size.png': size,
      },
      for (final (density, size) in [
        ('mdpi', 48),
        ('hdpi', 72),
        ('xhdpi', 96),
        ('xxhdpi', 144),
        ('xxxhdpi', 192),
      ])
        'android/app/src/main/res/mipmap-$density/ic_launcher.png': size,
    };
    for (final entry in paths.entries) {
      final size = entry.value;
      final recorder = PictureRecorder();
      final canvas = Canvas(recorder)..scale(size / 120);
      canvas.drawColor(const Color(0xff164733), BlendMode.src);
      canvas.drawCircle(
        const Offset(60, 60),
        49,
        Paint()..color = const Color(0xff326544),
      );
      drawInsect(
        canvas,
        const Offset(60, 91),
        species: Species.weaver,
        scale: .82,
        queen: true,
      );
      final picture = recorder.endRecording();
      final image = await picture.toImage(size, size);
      final data = await image.toByteData(format: ImageByteFormat.png);
      await File(entry.key).writeAsBytes(data!.buffer.asUint8List());
      image.dispose();
      picture.dispose();
    }
  });
}

import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';

/// Run flutter test tool/render_sand.dart to bake the soil material. Every
/// lookup wraps, so even shadows and grains across the tile edges match.
void main() {
  test(
    'Bake seamless sand with rough mineral faces and contact shadows',
    () async {
      const size = 768;
      final random = Random(71);
      final heights = Float32List(size * size);
      final minerals = Uint32List(size * size);
      int index(int x, int y) => y % size * size + x % size;
      double height(int x, int y) => heights[index(x, y)];
      double roll() => random.nextDouble();

      // Lay down fine grit first, then embed larger, angular chips. At each
      // pixel the highest mineral face determines both height and colour.
      for (final (count, base) in [
        (90000, 1.8),
        (9200, 4.8),
        (850, 9.5),
        (72, 17.0),
      ]) {
        for (var n = 0; n < count; n++) {
          final x = random.nextInt(size), y = random.nextInt(size);
          final r = base * (.6 + roll());
          final span = (r * 1.24).ceil();
          final ratio = 1 + .95 * roll();
          final angle = roll() * 2 * pi;
          final a = cos(angle) / r, b = sin(angle) / r;
          final tilt = roll() - .5;
          final top = 1.4 + r * (.16 + .32 * roll());
          final hardness = .5 + .35 * roll();
          const palette = [
            0xffe6d8c5,
            0xffddd3c7,
            0xfffff4de,
            0xffedd3b2,
            0xffcaa580,
            0xffbcb4a9,
            0xffe5cfba,
            0xff9e8b75,
          ];
          final mineral = palette[random.nextInt(palette.length)];
          for (var j = -span; j <= span; j++) {
            for (var i = -span; i <= span; i++) {
              final u = i * a + j * b, v = (j * a - i * b) * ratio;
              final d = u * u + v * v + .23 * u * v + .13 * u * u * u;
              if (d > 1.1) continue;
              final face = min(hardness + tilt * v, 1 - .35 * (u - v).abs());
              final h = top * min(sqrt(max(0.0, 1.1 - d)), face) + .34 * roll();
              final k = index(x + i, y + j);
              if (h > heights[k]) {
                heights[k] = h;
                minerals[k] = mineral;
              }
            }
          }
        }
      }

      final pixels = Uint8List(size * size * 4);
      for (var y = 0; y < size; y++) {
        for (var x = 0; x < size; x++) {
          final k = index(x, y), h = heights[k];
          final dx = height(x + 1, y) - height(x - 1, y);
          final dy = height(x, y + 1) - height(x, y - 1);
          final light =
              ((dx * .52 + dy * .69 + 1.25) / sqrt(dx * dx + dy * dy + 2.56))
                  .clamp(0.0, 1.0);
          var shade = 0.0;
          for (final d in const [1, 2, 4, 8]) {
            // Occlusion in crevices and shadows cast from the upper left.
            final rim =
                (height(x - d, y) +
                    height(x + d, y) +
                    height(x, y - d) +
                    height(x, y + d)) *
                .25;
            shade += max(0.0, rim - h) * .21 / d;
            shade += max(0.0, height(x - d, y - d) - h - d * .65) * .19 / d;
          }
          final value =
              (.39 + light * .66) * (.85 + .26 * roll()) / (1 + shade);
          final glint = pow(light, 32) * 65;
          final mineral = minerals[k] == 0 ? 0xff826657 : minerals[k];
          for (var c = 0; c < 3; c++) {
            final channel = mineral >> (16 - c * 8) & 255;
            pixels[k * 4 + c] = min(255, (channel * value + glint).round());
          }
          pixels[k * 4 + 3] = 255;
        }
      }
      final buffer = await ImmutableBuffer.fromUint8List(pixels);
      final descriptor = ImageDescriptor.raw(
        buffer,
        width: size,
        height: size,
        pixelFormat: PixelFormat.rgba8888,
      );
      final codec = await descriptor.instantiateCodec();
      final image = (await codec.getNextFrame()).image;
      final data = await image.toByteData(format: ImageByteFormat.png);
      await File('assets/sand.png').writeAsBytes(data!.buffer.asUint8List());
      image.dispose();
      codec.dispose();
      descriptor.dispose();
      buffer.dispose();
    },
  );
}

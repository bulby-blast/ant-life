import 'dart:ui';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter/services.dart';

/// One seamless mineral surface for the ground, chambers and tunnel walls.
abstract final class Earth {
  static ImageShader? sand;

  static Future<void> load() async {
    if (sand != null) return;
    try {
      final data = await rootBundle.load('assets/sand.png');
      final codec = await instantiateImageCodec(Uint8List.sublistView(data));
      final image = (await codec.getNextFrame()).image;
      codec.dispose();
      sand = ImageShader(
        image,
        TileMode.repeated,
        TileMode.repeated,
        Matrix4.identity().storage,
        filterQuality: FilterQuality.medium,
      );
      image.dispose();
    } catch (error) {
      // A cached offline game can still draw the terrain in its base colours.
      debugPrint('Could not load sand: $error');
    }
  }
}

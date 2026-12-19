import 'dart:math';
import 'dart:typed_data';
import 'dart:ui';

import 'package:ant_life/art/camera.dart';
import 'package:ant_life/art/earth.dart';
import 'package:ant_life/art/mesh.dart';
import 'package:ant_life/game/nest.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Each visible rock face covers a patch of sand', () {
    for (final sides in [6, 7, 8]) {
      final mesh = _StoneMesh(
        Camera(const Size.square(128), const Spot(0, 0), 0, .1, 100),
      );
      mesh.oval(
        const Frame(Spot(0, 0)),
        12,
        10,
        12,
        0xffffffff,
        sides: sides,
        stone: true,
      );
      expect(mesh.faces, greaterThan(0));
      expect(mesh.smallestArea, greaterThan(.01), reason: '$sides sides');
    }
  });

  test(
    'Sand grains have contrast and stay on the ground as the camera pans',
    () async {
      await Earth.load();
      expect(Earth.sand, isNotNull);

      Future<Uint8List> render(double shift) async {
        // Look straight down at one world unit per pixel.
        final camera = Camera(
          const Size.square(128),
          Spot(shift, 0),
          0,
          pi / 2,
          128,
          focalScale: 1 / .89,
        );
        final mesh = Mesh(camera);
        final a = mesh.vertex(const Spot(-160, 0, -160), 0xffffffff);
        final b = mesh.vertex(const Spot(160, 0, -160), 0xffffffff);
        final c = mesh.vertex(const Spot(160, 0, 160), 0xffffffff);
        final d = mesh.vertex(const Spot(-160, 0, 160), 0xffffffff);
        mesh.tri(a, b, c);
        mesh.tri(a, c, d);
        final recorder = PictureRecorder();
        mesh.flush(Canvas(recorder), sandScale: 2);
        final picture = recorder.endRecording();
        final frame = await picture.toImage(128, 128);
        final pixels = await frame.toByteData();
        frame.dispose();
        picture.dispose();
        return pixels!.buffer.asUint8List();
      }

      final first = await render(0);
      final moved = await render(16);
      var error = 0, high = 0, low = 255;
      for (var y = 4; y < 124; y++) {
        for (var x = 5; x < 105; x++) {
          final i = (y * 128 + x) * 4;
          final red = first[i + 16 * 4];
          low = min(low, red);
          high = max(high, red);
          error += (red - moved[i]).abs();
        }
      }
      expect(high - low, greaterThan(80));
      expect(error / 12000, lessThan(1));
    },
  );
}

class _StoneMesh extends Mesh {
  _StoneMesh(super.camera);

  int faces = 0;
  double smallestArea = double.infinity;

  @override
  void tri(Vertex a, Vertex b, Vertex c, {double bias = 0}) {
    final u = b.source - a.source;
    final v = c.source - a.source;
    final area = (u.x * v.z - u.z * v.x).abs() / 2;
    smallestArea = min(smallestArea, area);
    faces++;
  }
}

import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../art/camera.dart';
import '../game/colony.dart';
import '../game/nest.dart';
import '../game/pose.dart';

class Selection {
  Selection(this.game) : ants = {game.queen};
  final Colony game;
  final Set<Ant> ants;
  bool adding = false;
  Offset? origin;
  Rect? box;

  void replace(Iterable<Ant> next) {
    ants
      ..clear()
      ..addAll(next);
  }

  Offset body(Ant ant, Camera camera) =>
      camera.screen(ant.at.above(25 * modelScale(ant, game.species)));

  Iterable<Ant> _visible(Camera camera) => game.ants.where(
    (a) =>
        a != camera.viewer &&
        a.underground == camera.underground &&
        camera.visible(a.at, 80),
  );

  bool selectAt(Offset tap, Camera camera, {required bool toggle}) {
    double distance(Ant a) => (tap - body(a, camera)).distance;
    final hits = _visible(camera).where((a) {
      final scale = camera.focal / max(1.0, camera.project(a.at).z);
      return distance(a) < max(24, scale * modelScale(a, game.species) * 48);
    }).toList()..sort((a, b) => distance(a).compareTo(distance(b)));
    if (hits.isEmpty) return false;
    final first = hits.first;
    final cluster = hits
        .where((a) => distance(a) - distance(first) < 12)
        .toList();
    if (toggle) {
      final ant = cluster.where((a) => !ants.contains(a)).firstOrNull ?? first;
      // The latest ant you pick leads the group, including its eye view.
      if (!ants.remove(ant)) replace([ant, ...ants]);
    } else {
      final index = ants.length == 1 ? cluster.indexOf(ants.first) : -1;
      replace([cluster[(index + 1) % cluster.length]]);
    }
    return true;
  }

  void finish(Camera camera, {required bool additive}) {
    if (box case final bounds?) {
      if (!additive) ants.clear();
      ants.addAll(
        _visible(camera).where((a) => bounds.contains(body(a, camera))),
      );
    }
    cancel();
  }

  void cancel() {
    origin = null;
    box = null;
  }
}

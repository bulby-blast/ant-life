import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../art/insects.dart';
import '../game/colony.dart';
import '../game/nest.dart';

/// Use the same positions for small touch targets and large mouse drags.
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

  Offset body(Ant ant, Size size) {
    final scale = min(size.width / 1200, size.height / 700).clamp(.52, 2.5);
    return Offset(
      ant.at.x * size.width / 1200,
      ant.at.y * size.height / 700 - 25 * scale * antScale(ant, game.species),
    );
  }

  void selectAt(Offset tap, Size size, {required bool toggle}) {
    double distance(Ant a) => (tap - body(a, size)).distance;
    final scale = min(size.width / 1200, size.height / 700).clamp(.52, 2.5);
    final hits =
        game.ants
            .where(
              (a) =>
                  distance(a) < max(25, scale * antScale(a, game.species) * 54),
            )
            .toList()
          ..sort((a, b) => distance(a).compareTo(distance(b)));
    if (hits.isEmpty) {
      if (!toggle) ants.clear();
      return;
    }
    // Repeated taps can reach an ant hidden behind a nestmate.
    final first = hits.first;
    final cluster = hits
        .where((a) => distance(a) - distance(first) < 12)
        .toList();
    if (toggle) {
      final ant = cluster.where((a) => !ants.contains(a)).firstOrNull ?? first;
      if (!ants.add(ant)) ants.remove(ant);
    } else {
      final index = ants.length == 1 ? cluster.indexOf(ants.first) : -1;
      replace([cluster[(index + 1) % cluster.length]]);
    }
  }

  void finish(Size size, {required bool additive}) {
    if (box case final bounds?) {
      if (!additive) ants.clear();
      ants.addAll(game.ants.where((a) => bounds.contains(body(a, size))));
    }
    cancel();
  }

  void cancel() {
    origin = null;
    box = null;
  }
}

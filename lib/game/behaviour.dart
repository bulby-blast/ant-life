part of 'colony.dart';

/// Each idle ant checks a few needs twice a second, on its own turn.
/// Incoming deliveries and reserved egg slots prevent duplicate errands.
extension Instincts on Colony {
  void _choose(Ant ant) {
    if (ant.caste == Caste.queen) {
      if (ant.room == -1 && capacity.first > 0) {
        ant.go(0);
      } else if (ant.room == -1) {
        ant.walk(surface, 5);
      } else {
        ant.step(
          center(ant.room) +
              Spot(-27 * cos(ant.id * 2.4), 0, 34 * sin(ant.id * 2.4)),
          2,
        );
      }
      return;
    }
    if (tick >= ant.nextChoice) {
      ant.nextChoice = tick + 15 + ant.id % 5;
      if (_help(ant)) return;
      if (ant.room == -1) {
        ant.go(0);
        return;
      }
      if ((tick + ant.id * 43) % 180 < 15) {
        final rooms = capacity
            .asMap()
            .keys
            .where((i) => capacity[i] > 0)
            .toList();
        ant.go(rooms[(tick ~/ 180 + ant.id) % rooms.length]);
        return;
      }
    }
    if (ant.room == -1) return;
    ant.step(
      center(ant.room) +
          Spot(
            48 * sin(tick / 48 + ant.id * 3),
            0,
            38 * cos(tick / 55 + ant.id * 2),
          ),
      1.3,
    );
  }

  bool _help(Ant ant) {
    final enemy = bug;
    if (enemy != null &&
        enemy.kind.hostile &&
        ant.caste == Caste.army &&
        ants.length > enemy.kind.minimum) {
      attack([ant], manual: false);
      return true;
    }
    final meals = food + 2 * ants.where((a) => a.job?.duty == Duty.food).length;
    final drinks =
        water + 2 * ants.where((a) => a.job?.duty == Duty.water).length;
    if (min(meals, drinks) < 3) {
      gather(ant, meals <= drinks ? Duty.food : Duty.water, manual: false);
      return true;
    }
    if (ant.caste == Caste.worker && eggs.any((e) => !e.moved && e.room == 0)) {
      for (final i in capacity.asMap().keys.skip(1).toList().reversed) {
        if (carry(ant, i, manual: false)) return true;
      }
    }
    final rooms = capacity.where((n) => n > 0).length;
    if ((rooms < 2 + ants.length ~/ 4 || !hasRoom) &&
        !ants.any((a) => a.job?.duty == Duty.dig)) {
      final site = capacity.asMap().keys.where(canDig).firstOrNull;
      if (site != null) return dig(ant, site, manual: false);
    }
    return false;
  }
}

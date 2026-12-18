import 'package:ant_life/game/colony.dart';

/// Start in an open chamber without advancing the invasion or egg clocks.
void startInNest(Colony game) {
  game.capacity[0] = 1;
  game.queen
    ..room = 0
    ..at = game.center(0);
}

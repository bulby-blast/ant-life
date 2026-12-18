import 'dart:math';

import 'colony.dart';
import 'nest.dart';

/// A visiting scout walks the passage between the entrance and the nursery.
/// Coordinates are relative to the rival's entrance. The rest of the colony
/// can carry on with its orders, including an unfinished dig.
class NestVisit {
  NestVisit(this.nest);
  final Rival nest;
  final scout = Ant(1, -1)..at = const Spot(0, 0, -20);
  double yaw = 0;
  double tilt = 0;
  double zoom = 1;
  Spot? target;
  bool guided = true;

  static const doorway = 146.0;
  static const queen = Spot(18, 70, 255);
  static const arrival = Spot(0, 70, 149);
  bool get inNursery => scout.at.z >= doorway;

  // A gently sloping floor links the two level chambers.
  static double floor(double z) {
    final t = ((z - 20) / 126).clamp(0.0, 1.0);
    return 70 * t * t * (3 - 2 * t);
  }

  static double width(double z) {
    final hall = 76 * exp(-pow(z / 55, 2));
    final nursery = 129 * exp(-pow((z - 253) / 101, 2));
    return 44 + hall + nursery;
  }

  void goToQueen() {
    yaw = tilt = 0;
    zoom = 1;
    guided = true;
    target = null;
  }

  void walkTo(Spot destination) {
    guided = false;
    target = destination;
  }

  void step(Spot? direction) {
    if (direction != null) {
      guided = false;
      target = null;
    }
    final from = scout.at;
    // From behind the queen, go round her brood before returning to the
    // viewing spot. A direct line would get stuck on the eggs.
    final side = from.x.isNegative ? -107.0 : 107.0;
    final destination = !guided
        ? target
        : from.z >= 311 && from.x.abs() < 100
        ? Spot(side, 70, 312)
        : from.z > 193
        ? Spot(side, 70, 180)
        : arrival;
    if (direction == null && destination == null) return;
    final delta = direction ?? destination! - from;
    final flat = Spot(delta.x, 0, delta.z);
    final distance = direction != null ? 2.5 : min(flat.magnitude, 2.5);
    final attempt = from + flat.unit * distance;
    final z = attempt.z.clamp(-52.0, 345.0);
    final limit = width(z) - 22;
    var x = attempt.x.clamp(-limit, limit);
    // Keep the scout clear of the queen and her eggs.
    var depth = z;
    if (depth > 193 && depth < 311 && x.abs() < 94) {
      if (from.z <= 193 || from.z >= 311) {
        depth = from.z <= 193 ? 193 : 311;
      } else {
        x = from.x.sign * 94;
      }
    }
    final next = Spot(x, floor(depth), depth);
    final travel = next.distanceTo(from);
    scout.step(next, travel);
    if (guided && next.distanceTo(arrival) < .01) {
      scout.at = arrival;
      guided = false;
    } else if (!guided &&
        destination != null &&
        (travel < .001 || next.distanceTo(destination) < .01)) {
      target = null;
    }
  }
}

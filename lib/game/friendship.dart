import 'dart:math';

import 'colony.dart';
import 'nest.dart';

const roomSize = 6;
const lobby = 'CLEARING';
const teamScoops = 4;
const helpSeconds = 30;
final nicknamePattern = RegExp(r'^[a-zA-Z0-9][a-zA-Z0-9 _-]{0,15}$');

enum Bond { self, nearby, sent, incoming, friend, declined }

/// The map shares counts with friends. The ants and their orders stay local.
typedef Supplies = ({int ants, int food, int water});

extension Teamwork on Colony {
  Supplies get supplies => (ants: ants.length, food: food, water: water);

  // All friendships share one doorway so rejoining never creates extra rooms.
  void openMeetingRoom() {
    if (capacity.first == 0 || meetingRoom != null) return;
    final home = center(0);
    for (var i = 0; ; i++) {
      final angle = i * pi / 6;
      final distance = 285.0 + 160 * (i ~/ 12);
      final end = home + Spot(sin(angle) * distance, 36, cos(angle) * distance);
      if (sites.every((s) => s.at.distanceTo(end) >= 155)) {
        meetingRoom = addRoom(end, 0);
        return;
      }
    }
  }

  bool get atMeeting =>
      meetingRoom != null &&
      ants.any((a) => !a.defeated && a.room == meetingRoom);

  void receiveHelp(String name) {
    food += 2;
    water += 2;
    say('$name sent 2 food and 2 water!');
    cue = Cue.lay;
  }
}

class PlayerPin {
  const PlayerPin(
    this.id,
    this.name,
    this.slot,
    this.bond,
    this.supplies, {
    this.species = Species.weaver,
    this.visiting = false,
    this.mine = 0,
    this.theirs = 0,
  });

  final Species species;
  final bool visiting;
  final int mine, theirs;

  final int id, slot;
  final String name;
  final Bond bond;
  final Supplies? supplies;

  Map<String, Object> toJson() => {
    'id': id,
    'name': name,
    'slot': slot,
    'bond': bond.name,
    'species': species.name,
    if (bond == Bond.friend) ...{
      'visiting': visiting,
      'mine': mine,
      'theirs': theirs,
    },
    if (supplies case final counts?) ...{
      'ants': counts.ants,
      'food': counts.food,
      'water': counts.water,
    },
  };

  factory PlayerPin.fromJson(Map<String, dynamic> data) => PlayerPin(
    data['id'] as int,
    data['name'] as String,
    data['slot'] as int,
    Bond.values.byName(data['bond'] as String),
    data['ants'] == null
        ? null
        : (
            ants: data['ants'] as int,
            food: data['food'] as int,
            water: data['water'] as int,
          ),
    species: Species.values.byName(data['species'] as String? ?? 'weaver'),
    visiting: data['visiting'] == true,
    mine: data['mine'] as int? ?? 0,
    theirs: data['theirs'] as int? ?? 0,
  );
}

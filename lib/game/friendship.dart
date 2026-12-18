import 'colony.dart';

const roomSize = 6;
const helpSeconds = 30;
final nicknamePattern = RegExp(r'^[a-zA-Z0-9][a-zA-Z0-9 _-]{0,15}$');

enum Bond { self, nearby, sent, incoming, friend, declined }

/// The map shares counts with friends. The ants and their orders stay local.
typedef Supplies = ({int ants, int food, int water});

extension Teamwork on Colony {
  Supplies get supplies => (ants: ants.length, food: food, water: water);

  void receiveHelp(String name) {
    food += 2;
    water += 2;
    say('$name sent 2 food and 2 water!');
    cue = Cue.lay;
  }
}

class PlayerPin {
  const PlayerPin(this.id, this.name, this.slot, this.bond, this.supplies);

  final int id, slot;
  final String name;
  final Bond bond;
  final Supplies? supplies;

  Map<String, Object> toJson() => {
    'id': id,
    'name': name,
    'slot': slot,
    'bond': bond.name,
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
  );
}

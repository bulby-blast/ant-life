# Development guide

## Where to make a change

| Directory | Responsibility |
| --- | --- |
| [game](../lib/game/) | Plain Dart rules, paths, encounters, map generation and save format |
| [art](../lib/art/) | Perspective camera, 3D meshes, models, scenery and icons |
| [ui](../lib/ui/) | Menus, controls, input, screen changes and the map |
| [services](../lib/services/) | Local storage, sound playback and the room connection |
| [test](../test/) | Simulation tests and touch and mouse journeys |
| [tool](../tool/) | Run the room server and render launcher icons |

## Moving in 3D

A spot has three coordinates. X goes east, Y goes down and Z goes north. The ground function finds the height of the hill under a pair of X and Z coordinates.

```dart
final game = Colony('Explorer', Species.weaver, 42);
game.move([game.queen], ground(600, 300), explore: true);
game.advance(const Duration(seconds: 2));
expect(game.queen.at.z, 300);
```

Try changing 300 to −300 in the target and the check. The queen will walk south. The camera projects these same positions onto the screen and traces a ray back into the hills for each tap.

## Multiplayer rooms

The [Dart server](../tool/friends_server.dart) serves the web build and handles WebSockets at the friends endpoint. It keeps rooms in memory, checks requests and limits deliveries. Each connection owns one player. The [client](../lib/services/friends.dart) joins a shared clearing on startup. Private rooms have separate six-character codes. Each list shows nicknames and species. Only accepted friends see supply counts, meeting chamber visits and shared digging progress. The server tracks scoops per pair and rewards both players once they each reach the target. Only the chamber and earned supplies persist in the save. It never needs the save file or a real-world location.

The web build uses its own server by default. The local development ports 8731 and 8732 use the loopback room server on 8733. For a separately hosted client or a native Android build, set the ANT_SERVER Dart define to your secure WebSocket URL ending in /friends. For a separate browser origin, set the server’s ANT_ORIGIN environment variable to that exact HTTPS origin. GitHub Pages alone cannot run the Dart process. The Wi-Fi setup is intended for a trusted network.

Run the [two-client checks](../test/friends_test.dart) and [map controls](../test/player_map_test.dart) together.

```sh
flutter test test/friends_test.dart test/player_map_test.dart
```

## How time works

The Flutter ticker reports how much time has passed. The colony runs 30 small steps per game second. It carries leftover time into the next frame. At 30 frames per second an ant usually moves once per frame. At 120 frames per second it usually moves once every four frames.

A test can skip ahead without drawing anything.

```dart
final game = Colony('Explorer', Species.weaver, 42);
game.dig(game.ants.first, 0);
game.advance(const Duration(seconds: 6));
game.lay();
game.advance(const Duration(seconds: 60));
expect(game.workers, 1);
```

Try changing the 60 to 59. The egg should still be in its chamber, so the worker count should be zero.

## Style and checks

- Follow Effective Dart, the Dart formatter and the rules in [analysis_options.yaml](../analysis_options.yaml). Use single quotes, final locals where possible and explicit return types. The analyzer checks casts, inference and generic types strictly.
- Keep rules in plain Dart. Add one test for the action and one for a boundary such as a full chamber. Route touch, mouse and keyboard actions to the same simulation methods.
- Keep drawing code free of simulation changes. Give each screen and reusable control a small job. Add new fields to the save format when the game needs to remember them. Migrate the save or change the storage key for incompatible changes.
- Run the [project checks](../README.md#check-changes) before sharing changes. Verify Android on a tablet once the Android toolchain is available.

Regenerate the launcher icons after changing the queen artwork.

```sh
flutter test tool/render_icons.dart
```

## How ants choose jobs

The [ant brain atlas](https://pmc.ncbi.nlm.nih.gov/articles/PMC12911532/) describes the structure of an ant brain. The game uses simple, hand-written decisions. Each ant has its own job, route and next decision time. The [behaviour rules](../lib/game/behaviour.dart) run for idle helpers about twice a game second. [Work](../lib/game/work.dart) handles movement and deliveries. [Battle](../lib/game/battle.dart) checks how many attackers actually reached their target.

Try watching a worker after the queen lays an egg. A worker sees two meals left. She goes for berries. A second worker counts the two meals already on the way and can decide to fetch water instead. Try raising the supply target from three to five to see how their priorities change.

With much larger colonies, keep counters for incoming supplies and reserved egg spaces instead of scanning every ant at decision time. Measure drawing separately from the simulation.

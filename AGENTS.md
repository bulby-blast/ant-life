# Working on Ant Life

Ant Life is a multiplayer ant simulation for browsers and Android tablets. Use Dart and Flutter for both targets.

## Game development

- Keep simulation rules in plain Dart so tests can move the world forward without drawing a frame.
- Give touch and mouse input the same game actions. For example, tapping and clicking food should both select it. Avoid actions that only work on hover.
- Keep simulation time independent of screen refresh rate. Check that a slower tablet and a faster computer agree on how far an ant moves in one second.
- When changing multiplayer behavior, test with two clients and check that both see the same result.

## Working in this repository

- The repository starts with setup files only. Add launch instructions to the README when the Flutter app exists.
- Make small, focused changes. Explain new ideas with a short example and one thing the learner can change.
- Keep personal details, credentials and machine-specific paths out of tracked files.
- Once the Flutter app exists, format changed Dart files and run the relevant checks from the app directory.

```sh
dart format lib test
flutter analyze
flutter test
flutter build web
```

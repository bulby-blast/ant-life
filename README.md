# Ant Life

Ant Life is a planned multiplayer ant simulation for web browsers and Android tablets. The goal is for players on different devices to see and interact with the same ant world.

The project is in the setup stage. There is no playable build yet.

## First experiment

Start with one ant and a piece of food. Tap or click the ground to place the food. Watch the ant walk towards it, then move the food and see whether the ant changes direction.

Once that works on one device, try it in two browsers. Can a player in one window move the food and see the same ant turn in both windows?

## How it will work

- **Dart** will handle the rules for ants, food and the world.
- **Flutter** will draw the world and handle touch, mouse and keyboard input. The web and Android versions will share the same Dart code.
- **Multiplayer** will need a way to keep the world in sync. The networking design is still open.

## Set up a development computer

1. [Install the stable Flutter SDK](https://docs.flutter.dev/install). It includes Dart.
2. In VS Code, install the [Flutter](https://marketplace.visualstudio.com/items?itemName=Dart-Code.flutter) and [Dart](https://marketplace.visualstudio.com/items?itemName=Dart-Code.dart-code) extensions.
3. Open a terminal and check the installation.

```sh
flutter --version
dart --version
flutter doctor
```

For browser development, follow the [Flutter web setup guide](https://docs.flutter.dev/platform-integration/web/setup). To build an installable Android app, follow the [Android setup guide](https://docs.flutter.dev/platform-integration/android/setup).

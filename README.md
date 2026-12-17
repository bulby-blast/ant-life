# Ant Life

Build an ant colony in a tiny forest. This first playable draft is a single-player Flutter game for web browsers and Android tablets.

Choose **Play**, pick a queen and select **Start colony**. Tap or click the **shovel** and wait for the first chamber. Choose the **egg**. While the egg grows, dig a second chamber. Try the **1×** button to speed up time.

- [How to play and what works](docs/implemented.md)
- [Original game concept](docs/game-concept.md)
- [Ideas for future versions](docs/ideas.md)
- [Code layout and coding style](docs/development.md)
- [Artwork and audio](docs/assets.md)

## Run in a browser

Install the [stable Flutter SDK](https://docs.flutter.dev/install) with Dart 3.14.3 or later.

### VS Code

Open the Ant Life folder and install the recommended Flutter extension. If VS Code asks which configuration to use, choose **Build and Run App**.

- **F5** builds the game and starts it with the debugger.
- **Ctrl+F5** runs the game without debugging.
- **Shift+F5** stops a running game.
- **Ctrl+Shift+B** builds a release in `build/web` without starting the game.

Flutter opens Chrome or the browser set by `CHROME_EXECUTABLE`, such as Brave. VS Code uses port 8732 and a separate browser profile. Saves from the terminal version on port 8731 stay separate.

### Terminal

From the repository root, run the following commands.

```sh
flutter pub get
flutter run -d web-server --web-hostname 127.0.0.1 --web-port 8731
```

Open [Ant Life](http://127.0.0.1:8731/) in Brave. Keep the terminal open while you play. Press Ctrl+C to stop the server. Use the same browser, address and port to keep using the same local save.

For a release build with the Flutter web renderer bundled locally, stop the development server and run these commands.

```sh
flutter build web --no-web-resources-cdn
python3 -m http.server 8731 --bind 127.0.0.1 --directory build/web
```

## Run on Android

Follow the [Flutter Android setup guide](https://docs.flutter.dev/platform-integration/android/setup). Connect an Android tablet with USB debugging enabled or launch an emulator.

```sh
flutter doctor
flutter devices
flutter run
```

Choose the tablet if Flutter offers a list. The Android project uses development signing. It has not been tested on a physical tablet.

## Check changes

```sh
dart format lib test tool
flutter analyze
flutter test
flutter build web
```

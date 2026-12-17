# Ant Life

**[Play Ant Life in your browser](https://bulby-blast.github.io/ant-life/)**

Build an ant colony in a 3D forest. This first playable draft is a single-player Flutter game for web browsers and Android tablets.

Choose **Play**, pick a queen and select **Start colony**. Tap or click the **shovel** and wait for the first chamber. Tap the **egg** to lay an egg. The button counts down 25 game seconds until that queen can lay again. Each egg takes one game minute to hatch. Watch for the gold army egg! Try the **1×** button to speed up time.

Drag to look around. Pinch or scroll to zoom. Steer with the joystick, WASD or the arrow keys. You can also tap the ground to walk there. Select **Acid** or press **F**, then tap a bug or a purple seed pod to fire. Tap **Acid** again to stop aiming. The house sends your selected ants home. Press **Shift** or tap **Deselect** to let go of them while they finish their orders. **Nest** and **Surface** change the camera view.

Choose the **sword** or press **E**, then tap an enemy to attack it. Try chasing a guard, biting open a purple seed pod or attacking a red flag.

Press **Space** or tap **Tunnel** to dig down. Move underground with WASD, the arrow keys or the joystick. Point the gold arrow at dirt to dig farther. At an open passage, **Space** builds a wall. Press again to dig through it. A queen hatches every 5 to 10 eggs. Tap the crown to switch queens.

Open **Map** and choose **Colonies** to find all 18 rival nests. Tap **Watch** to see a queen and her eggs. Stay outside the red rings to avoid guard bites on the surface. When rivals dig into your nest, select some ants and tap **Defend**. Use **Acid** on the red attackers or let your team fight up close.

Select a team and choose **Raid** on the map to win another nest. Tap its green arrow to connect the tunnels and select your new queen.

- [How to play and what works](docs/implemented.md)
- [Original game concept](docs/game-concept.md)
- [Ideas for future versions](docs/ideas.md)
- [Code layout and coding style](docs/development.md)
- [Artwork and audio](docs/assets.md)

## Install the web app

Open the game link in a browser and choose **Install app** in the top right of the main menu. Accept the browser’s install prompt if offered. If the game shows instructions instead, check the browser menu or Share for **Install app** or **Add to Home Screen**. You can also bookmark the game and play in a tab.

Each browser and game address has its own save. Opening the hosted game for the first time starts with an empty save and leaves your local colony alone. Use the same browser and address to return to that colony.

## Publish to GitHub Pages

Every push to the main branch runs the [Pages workflow](https://github.com/bulby-blast/ant-life/actions/workflows/pages.yml). It checks the code, runs the tests, builds the Flutter web game and publishes the contents of the web build. You can also choose **Run workflow** on the main branch to publish again.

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

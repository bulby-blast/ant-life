# Ant Life

**[Play Ant Life in your browser](https://bulby-blast.github.io/ant-life/)**

Build an ant colony in a 3D forest. This Flutter game runs in web browsers and on Android tablets. The [shared player map](#play-together-on-wi-fi) works when you run the room server. The GitHub Pages link above runs the solo game.

## How to play

Choose **Play**, pick a queen and select **Start colony**. Tap **Tools** or press **T** to reveal the small action buttons. Tap the ground to hide them again. Choose the **shovel** once. Watch the queen lift and toss eight grains of soil to open her first chamber. This takes about six game seconds. Tap the **egg** or leave the queen resting in the chamber for five game seconds and she’ll lay it herself. Each queen waits 25 game seconds between eggs. To lay every egg yourself, open **Pause** and tap **Auto eggs on** to switch it off. Each egg takes one game minute to hatch. Watch for the gold army egg! Try the **1×** button to speed up time.

Select an ant and press **1** or tap **Ant eyes** to see through its eyes. The camera follows its head as it walks, bites and digs. If you pick several ants one at a time, you see through the last one you picked. Drag to look around. Press **1** again or tap **Zoom out** to return to the outside view.

The camera starts zoomed out. Pinch or scroll to zoom in. Steer with the joystick under **Tools**, WASD or the arrow keys. You can also tap the ground to walk there. Select **Acid** or press **F**, then tap a bug or a purple seed pod to fire. Tap **Acid** again to stop aiming. The house sends your selected ants home. Press **X** or tap **Deselect** to let go of them while they finish their orders. **Nest** and **Surface** change the camera view.

The heart appears under **Tools** and whenever your lead ant loses lives. Workers start with 10, soldiers with 20 and queens with 30. A bite costs 4 lives. Acid takes 1 on impact and 1 each second for 5 more seconds. At zero lives, your ant rests for 10 game seconds and returns home.

Walk close to a rival guard and your ant will turn and bite automatically. Steer away to escape. To chase a particular guard, choose the **sword** or press **E**, then tap the guard. You can also use the sword to bite open a purple seed pod or attack a red flag.

Tap **Shift** to dig straight down or **Enter** to dig straight up. For one diagonal scoop, tap **↓ twice** for left or **↑ twice** for right, release the arrow, then tap **Shift** or **Enter**. For example, **↓ ↓ Enter** digs up and left. On a touchscreen, tap **Dig up**, **Dig down** or one of the four angled arrows.

Hold **Shift** and drag to select a group.

Press **Space** or tap **Tunnel** once to toss 10 grains of soil and take a small step. Your ant waits for the next press. Eight scoops complete a fresh tunnel. Move underground with WASD, the arrow keys or the joystick. Point the gold arrow at dirt to dig farther. At an open passage, **Space** builds a wall. Press again to dig through it. A queen hatches every 5 to 10 eggs. Tap the crown to switch queens.

Tap **Visit Clover** to walk down the tunnel through a scout’s eyes. Follow the scout straight to the queen or steer yourself. Drag to look around and tap the ground to walk. Tap **Find queen** to get back to the nursery and **Leave** to return to your ants.

Open **Map** and choose **Colonies** to find all 18 computer-controlled rivals. Tap **Visit** to go inside peacefully or **Watch** to see the nest from above. Stay outside the red rings to avoid guard bites on the surface. When rivals dig into your nest, select some ants and tap **Defend**. Use **Acid** on the red attackers or let your team fight up close.

Select a team and choose **Raid** on the map to win another nest. Tap its green arrow to connect the tunnels and select your new queen.

- [How to play and what works](docs/implemented.md)
- [Original game concept](docs/game-concept.md)
- [Ideas for future versions](docs/ideas.md)
- [Code layout and coding style](docs/development.md)
- [Artwork and audio](docs/assets.md)

## Play together on Wi-Fi

On one computer, open **Terminal → Run Task → Play Ant Life on Wi-Fi** in VS Code. The task builds the browser game and starts the room server. To do the same from a terminal, run these commands.

```sh
flutter build web --no-web-resources-cdn
dart run tool/friends_server.dart --lan
```

1. Use a trusted network. On each device, open the same network link printed in the terminal. Keep the terminal open. The link starting with 127.0.0.1 only works on the computer running the server.
2. Choose **Play** and pick a nickname. When your colony opens, tap the **online count** at the top. It includes you and everyone else in the same clearing. You can choose **Go offline** at any time.
3. Tap **Friend** next to a nickname. The other player can choose **Yes** or **No**. Any two ant types can connect. **Nest map** shows a green line between friends.
4. Dig your first chamber. Open the online list and tap **Meet** to send your selected ants into the meeting chamber. When a friend arrives, an ant of their species appears in your chamber.
5. Try a team dig. When you and your friend have each dug four scoops, both nests earn 2 food and 2 water. You can also tap **Send help** once every 30 seconds to give a friend a bonus of 2 food and 2 water.

For a private game, tap the online count, choose **Private room** and tap **Create room**. Share the six-character code only with people you know. Up to five others can choose **Private room**, enter that code and tap **Join**. Players in a private room see only the people in that room.

Friends see each other’s ant, food and water counts. Each person controls their own nest and battles. **Unlink**, leaving the room or disconnecting ends the link and shared progress. Your chamber and supplies stay in your save. Return to the same browser and address to use that save.

Wi-Fi games use TCP port 3000 by default for both the game and multiplayer. If a firewall blocks other devices, allow incoming TCP connections to this port from the trusted local network only. Changing the port gives the game a different browser address, so saves from an older address stay there.

To try two players on one computer, leave off the LAN option. Open [the local game](http://127.0.0.1:8733/) in a regular window and a private window so the saves stay separate. Stop the server with Ctrl+C when you finish.

## Install the web app

Open the game link in a browser and choose **Install app** in the top right of the main menu. Accept the browser’s install prompt if offered. If the game shows instructions instead, check the browser menu or Share for **Install app** or **Add to Home Screen**. You can also bookmark the game and play in a tab.

Each browser and game address has its own save. Opening the hosted game for the first time starts with an empty save and leaves your local colony alone. Use the same browser and address to return to that colony.

To erase a saved game, choose **Delete colony** on the main menu. Check the name and species, then choose **Delete forever** or **Keep colony**. Deleting a colony removes its progress permanently. Your settings and most-played species stay the same.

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

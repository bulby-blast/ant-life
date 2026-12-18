# Ant Life

**[Play Ant Life in your browser](https://bulby-blast.github.io/ant-life/)**

Build an ant colony in 2D or 3D. This Flutter game runs in web browsers and on Android tablets. Each mode has its own local save. The 3D game also has a [shared player map](#play-together-on-wi-fi) when you run the room server. The GitHub Pages link above runs the solo game.

## Play 2D

Choose **Play 2D** to start as a weaver queen. Steer with the joystick, arrow keys or WASD. The gold arrow shows which way you're facing.

- Press **Space** or tap **Dig** once to scatter 10 grains of soil and move one short step. Your queen stops even if you hold the button. Press again to dig farther.
- Press **Shift + Down Arrow** or tap **Moby Blast** to dig one space straight down, even if the queen is facing sideways.
- Press **F** or tap **Acid** to fire a spray of green acid and soil. It breaks through the first patch of dirt it hits.
- Press **E** or tap **Egg** to lay an egg. Watch it count down for five seconds, then hatch into a worker that explores your nest.

Use the magnifying glass to see more of your nest. Choose **Continue 2D** to return to it.

## Play 3D

Choose **Play 3D**, pick a queen and select **Start colony**. Tap or click the **shovel** once. Watch the queen lift and toss eight grains of soil to open her first chamber. This takes about six game seconds. Tap the **egg** or leave the queen resting in the chamber for five game seconds and she’ll lay it herself. Each queen waits 25 game seconds between eggs. To lay every egg yourself, open **Pause** and tap **Auto eggs on** to switch it off. Each egg takes one game minute to hatch. Watch for the gold army egg! Try the **1×** button to speed up time.

Drag to look around. Pinch or scroll to zoom. Steer with the joystick, WASD or the arrow keys. You can also tap the ground to walk there. Select **Acid** or press **F**, then tap a bug or a purple seed pod to fire. Tap **Acid** again to stop aiming. The house sends your selected ants home. Press **X** or tap **Deselect** to let go of them while they finish their orders. **Nest** and **Surface** change the camera view.

The heart shows your lead ant’s lives. Workers start with 10, soldiers with 20 and queens with 30. A bite costs 4 lives. Acid takes 1 on impact and 1 each second for 5 more seconds. At zero lives, your ant rests for 10 game seconds and returns home.

Walk close to a rival guard and your ant will turn and bite automatically. Steer away to escape. To chase a particular guard, choose the **sword** or press **E**, then tap the guard. You can also use the sword to bite open a purple seed pod or attack a red flag.

Press **Shift + Down Arrow** or tap **Moby Blast** to dig down one level. From the surface you enter the first chamber. Underground, point the gold arrow at dirt to blast a sloping tunnel to a deeper room. Hold **Shift** and drag to select a group.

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
2. Choose **Play 3D → Map → Players**. Pick different nicknames. One person chooses **Create room**. Up to five others enter the six-character code and choose **Join**. Give the code only to people you know.
3. Tap or click a name and choose **Friend**. The other player gets “Can you friend me?” Choose **Yes** to connect the colonies or **No** to decline.
4. Follow the green line on the player map. Choose your friend’s name and **Send help** to give them 2 extra food and 2 extra water. You can send help once every 30 real seconds. Try it while your friend watches their food count.

You can close the map and keep playing. Friends see each other’s ant, food and water counts. Each person controls their own nest and battles. Use **Unlink** to stop sharing with a friend. Leaving the room or disconnecting ends your links. The supplies you received stay in your local save. Return to the same browser and address to use that save.

Wi-Fi games use port 8734. To try two players on one computer, leave off the LAN option. Open [the local game](http://127.0.0.1:8733/) in a regular window and a private window so the saves stay separate. Stop the server with Ctrl+C when you finish.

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

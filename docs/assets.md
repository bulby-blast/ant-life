# Game assets

The forest and title were created with the built-in image generator. The final prompts are recorded below. Flutter draws the animated insects, chambers, map and floating pollen. The launcher icons use the same queen drawing. The short sounds in [assets/sounds](../assets/sounds/) are original combinations of synthesized notes. The bundled [Nunito font](../assets/fonts/Nunito.ttf) uses the [SIL Open Font License](../assets/fonts/OFL.txt).

## [sand.png](../assets/sand.png)

[The sand generator](../tool/render_sand.dart) builds a repeating tile of fine grit and larger chips. It uses the height of nearby grains to shade the gaps and light the exposed edges. The 3D ground and tunnel walls share this tile, so the game can draw the sand without recalculating every grain each frame.

To regenerate the tile from the project folder, run

```sh
flutter test tool/render_sand.dart
```

## [forest.png](../assets/forest.png)

> Stylized-concept artwork, a polished full-bleed title screen background for an original indie ant adventure game, cinematic widescreen 16:9 landscape. Illustration only, no text, no logo, no interface, no lettering. Ground-level macro shot in a lush miniature woodland after rain. On the RIGHT HALF, a single adorable, adventurous young red-orange weaver ant queen with a tiny elegant three-point gold crown between her two wiry curved antennae, six articulated legs, big glistening dark expressive eyes with highlights, shiny segmented russet shell, an inquisitive gentle smile, gazes left while standing on a sweeping, diagonally rising bright green leaf with gorgeous crystal dew drops. Show her whole silhouette, big and iconic, head centered around 67% width, feet at 70% height. Rim light outlines her against glowing warm yellow-green sun rays filtering between towering clover leaves, golden floating pollen sparks. Red mushrooms, little white daisies, ferns, tiny moss and jewel-like dew in the lower corners. Layered depth, beautiful painterly brush texture, handcrafted feature animation art direction, sculptural 3D volume, whimsical with rich deep emerald and teal shadows, glowing amber accents and crisp detailed foreground. Important: keep LEFT 45% a quiet, deep dark teal-green softly blurred pocket of shaded forest for overlaying a menu later, framed by shadowy foliage at edges. Sunlight is behind the queen on the right. No other insects. No UI or writing.

## [title.png](../assets/title.png)

> Logo-brand. Isolated illustrated game title wordmark on a TRANSPARENT BACKGROUND, landscape 2:1 wide, reading exactly "ANT LIFE" in two words on ONE single horizontal line. Both words same size. Only these 7 letters. Gorgeous iconic playful hand-lettered logo for a polished indie forest adventure game. Dramatic chunky rounded slightly irregular bouncy uppercase block lettering with gentle sculpted 3D bevels, warm ivory cream tops fading to buttery golden yellow at the base, rich warm honey gold dimensional undersides and thick very dark evergreen outline around letters for incredible contrast. A pair of tiny curved black-brown ant antennae coming out of top of letter A, a few glossy green leaves sprouting from the upper right end by the E with a dewdrop. Add a tiny daisy at the foot of A. Hand painted, luminous glints, tactile and crisp. Letters grouped tight, big legible and bold. Wide compact silhouette, no frame, no banner, no badge, no background, no character, no additional text. Center whole design in frame, use full width.

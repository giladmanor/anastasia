# Style guide: felt unicorns

This is the style guide of the first theme pack, `felt_unicorn`. The look is cloth cut-outs:
felt and fabric applique, with visible stitches and a soft fabric texture. The colors are pink,
rose, and lavender. Phase 1 has colors and textures only. Characters come later (brief,
section 9).

The data of the pack is in `theme.json`. The same values are in the Dart pack
`lib/core/theme/packs/felt_unicorn.dart`. A test (`test/theme/theme_pack_test.dart`) checks that
the two agree. If you change a value, change it in both files.

## Palette

The names give the role of each color. All text pairs have a contrast of 4.5:1 or more.

| Role | Hex | Rule |
|---|---|---|
| `primary` | `#C2336B` | Rose felt. Filled buttons, the app bar. |
| `onPrimary` | `#FFFFFF` | Text and icons on rose felt (contrast 5.3:1). |
| `primaryContainer` | `#F6B3CC` | Light rose felt. Selected chips, small shapes. |
| `onPrimaryContainer` | `#4A1E3F` | Text on light rose felt. |
| `secondary` | `#B8A1E6` | Lavender felt. The second felt color. |
| `onSecondary` | `#4A1E3F` | Text on lavender felt (contrast 6.0:1). |
| `secondaryContainer` | `#E3D6F7` | Light lavender felt. Elevated buttons. |
| `onSecondaryContainer` | `#4A1E3F` | Text on light lavender felt. |
| `accent` | `#F6C453` | Gold. Stars and sparkles only. |
| `onAccent` | `#4A1E3F` | Text on gold (contrast 8.4:1). |
| `surface` | `#FFF1F6` | Cream-pink felt. Cards, dialogs, fields, outlined buttons. |
| `feltEdge` | `#E7A4BF` | The cut edge of a light felt piece (the side of an outlined button). |
| `text` | `#4A1E3F` | Plum. Text and icons on light felt (contrast 9.7:1 on the background). |
| `shadow` | `#6B2350` | The soft shadow under a felt piece (used with an alpha of about 0.35). |

Rules:

- Do not use color as the only signal. Add a shape, an icon, or a sound.
- Use the gold accent for rewards only, so that it stays special.
- Do not put rose text on the pink background. Use plum.

## Background texture (procedural felt)

The background is not an image file. The app makes it in code at the start, from the values
below, with a fixed seed. So it needs no AI image and no `LICENSES.md` entry.

How the app makes the texture (`lib/core/theme/felt_texture.dart`):

1. A background isolate makes the base layer: light and dark patches from layered periodic
   value noise (two scales), and a fine grain.
2. The canvas paints many short, curved fibers on the base. Each fiber has a soft blur, and the
   light fibers also get a wide, faint halo. The halo makes the surface fluffy.
3. The noise and the fibers wrap at the edges, so the tile is seamless.
4. `FeltTextureCache` keeps the tile for the life of the app. The background repeats the tile
   with an `ImageShader` and adds a soft vignette. The background is in its own
   `RepaintBoundary`, so it does not repaint each frame.

| Parameter | Value | Effect |
|---|---|---|
| `baseColor` | `#F6C6D8` | The main color of the felt. |
| `lightColor` | `#FBDDE8` | The light patches. |
| `darkColor` | `#EDB0C8` | The dark patches. |
| `fiberLightColor` | `#A6FFF6FA` | The light fibers (the alpha sets how visible they are). |
| `fiberDarkColor` | `#55C2779E` | The dark fibers. |
| `seed` | `2024` | The seed of the random numbers. The same seed gives the same tile. |
| `tileSize` | `384` | The edge of the tile in logical pixels. |
| `mottle` | `0.6` | The strength of the light and dark patches (0 to 1). |
| `grain` | `0.05` | The strength of the fine grain (0 to 1). |
| `fiberDensity` | `420` | Fibers in each 100 x 100 logical pixel area. |
| `fiberLength` | `6` | The mean fiber length in logical pixels. |
| `softness` | `1.0` | The blur of the fibers in logical pixels. More gives a softer felt. |
| `fluff` | `0.7` | The strength of the soft halo around the fibers (0 to 1). |
| `vignetteColor` | `#33B85C86` | The color at the edges of the screen. |

The tile resolution is the device pixel ratio, from 1 to 2. On the Tab A9+, one tile is about
576 x 576 pixels (about 1.3 MB of memory).

## Stitches

All Material buttons, cards, dialogs, chips, menus, text fields, and the app bar get a running
stitch through the theme (`StitchedBorder`, `StitchedInputBorder`). Custom widgets (for example
number-pad keys and grid cells) use the `Stitched` widget.

A stitch line is a dashed thread a little inside the edge of the shape. The dashes have round
ends. The app fits a whole number of stitches into each outline, so there is no short stitch
where the line closes. Small, darker dots at the ends of each stitch show the holes in the felt.
A thread shadow, offset down and to the side, makes the thread look sewn on.

| Parameter | `onDark` | `onLight` | `small` |
|---|---|---|---|
| Use | Rose felt: filled buttons, FAB, app bar | Light felt: cards, outlined, elevated, and text buttons, dialogs, fields | Small shapes: icon buttons, chips, menus |
| `color` (thread) | `#FFF4E6` (cream) | `#D2487F` (rose) | `#D2487F` (rose) |
| `width` | 2.2 | 2.0 | 1.6 |
| `dashLength` | 8 | 7 | 4.5 |
| `gapLength` | 5 | 5 | 3.5 |
| `inset` | 5 | 5 | 3.5 |
| `holeColor` | `#66801F4A` | `#40801F4A` | `#40801F4A` |
| `holeRadius` | 1.4 | 1.3 | 1.0 |
| `shadowColor` | `#59501030` | `#33501030` | `#33501030` |
| `shadowOffset` | (0.7, 1.0) | (0.6, 0.9) | (0.5, 0.7) |

All lengths are in logical pixels.

## Shapes

- The corner radius of buttons and cards is 22. Dialogs use 28. Chips use 14.
- Icon buttons are round felt discs (surface color) with a small stitch.
- The app bar is a rose felt band with round bottom corners. It has stitches only on its long
  edges, because it goes across the full screen.
- A felt piece has a soft plum shadow (elevation 2 or 3). Do not use hard black shadows.

## Number-pad keys (`keyShadow`)

Each key of the number pad is a raised felt piece with a very soft shadow below it. The shadow
follows the round corners of the key and has blurred edges. When the child presses a key, the
shadow fades out and the key moves down, so that the key looks pushed into the felt. On
release, the shadow and the key come back. The input does not wait for the animation.

| Parameter | Value | Effect |
|---|---|---|
| `color` | `#6B2350` | The color of the shadow (plum, the `shadow` color of the palette). |
| `opacity` | 0.3 | The opacity of the shadow at rest. The blur makes it look fainter. |
| `blurRadius` | 12 | The blur in logical pixels. A large value gives soft edges. |
| `offset` | (0, 3) | The offset of the shadow at rest in logical pixels. |
| `pressDepth` | 3 | The distance that a pressed key moves down in logical pixels. |
| `pressDurationMs` | 100 | The time of the fade out on press. |
| `releaseDurationMs` | 180 | The time of the fade in on release. |

With "reduce motion", the key does not move and the shadow switches with no animation. Only the
pressed key repaints during the animation.

## Prompt templates (for later AI images)

```
# textures
Seamless tileable texture of {color} felt fabric, soft fibers, subtle stitching at the edges,
flat top-down view, even lighting, no objects, no text

# characters (phase 2)
Felt fabric applique illustration of {subject}, cut-out cloth pieces with visible stitching,
soft pastel pink and lavender palette, gentle shadows, flat front view, plain background,
children's picture book style, no text
```

## Negative rules

- No text in images.
- No realistic faces.
- No characters from films or brands (for example Disney princesses).

## Export sizes

Phase 1 has no image files: the background and the stitches are code. When the theme gets
image assets, export 1x and 2x for the tablet (1920 x 1200) and the Mac, in WebP or PNG. Keep
the originals in `source/`, and record each image in `LICENSES.md`.

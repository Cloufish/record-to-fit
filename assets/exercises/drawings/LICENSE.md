# Exercise drawings

The first letters of a file name say where the drawing comes from.

| Files | Source | Licence |
|---|---|---|
| `ek-*.svg` | [Everkinetic](https://github.com/everkinetic/data) | [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/) |
| `wg-*.svg` | [Workout Guide](https://github.com/bryllim/workout-guide), © 2026 Bryl Lim. Some of its first frames are adapted from Everkinetic | [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/) |
| `own-*.svg` | Drawn for Record to Fit with `tool/draw_exercises.dart` | None given yet, as for the rest of this repository |

## What was changed

`tool/import_drawings.dart` made the `ek-` and `wg-` files from the originals. It

- kept only the outlines, as plain black and white shapes
- cropped every exercise and scaled it to the same size
- lined up the frames of one exercise
- made the lines equally wide

The app draws them in the text colour of its theme. The changed files are under
CC BY-SA 4.0 too: you may share and change them if you name the sources above,
say what you changed and keep the same licence.

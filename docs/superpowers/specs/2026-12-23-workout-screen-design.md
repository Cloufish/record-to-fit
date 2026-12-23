# Design direction: "plate numerals", starting with the workout screen

Date: 2026-12-23 · Status: proposed by Claude at the owner's request ("propose a direction, start with the workout screen")

## Subject
A strength log used in a home gym, glanced at between sets with tired hands, and browsed later for progress. The workout screen matters most: it has to answer "what now, how much, how many" from arm's length.

## Point of view
Take the visual language from the equipment, not from app templates. Numbers on bumper plates and gym timers are wide, heavy and painted, so the numbers you act on (weight, reps, rest) are set wide and heavy at a size you can read from the bench. Everything else is quiet: narrow, light and grey. **That is the one bold move.** No gradients, no card stacks, no decorative chrome.

## Tokens
**Type:** one family, Archivo (variable, OFL, bundled offline). Its width axis does the work:
- **Numerals:** width 118–125, weight 750–800, tabular figures, 56 sp for set entry and 96 sp for the rest countdown.
- **Exercise name:** width 78, weight 700, 30 sp, tight leading, up to two lines.
- **Labels:** width 90, weight 600, 14 sp, sentence case.
- **Body:** width 100, weight 400, 16 sp.
- **Scale:** 12 · 14 · 16 · 20 · 30 · 56 · 96.
- **Weight axis:** the app's own text theme sets it explicitly, because `fontWeight` alone only fakes a bold on a variable font.

**Colour:** your accent stays your choice (or the wallpaper colours), used for the one primary action and the current set. Neutrals no longer take the accent's tint; they become fixed:
- **Light (chalk):** surface `#F1F3F0`, raised `#FFFFFF`, lines `#C5CBC6`, ink `#15181A`, muted `#4E5558`.
- **Dark (rubber mat):** surface `#121415`, raised `#1D2022`, lines `#3A4043`, ink `#E9ECE9`, muted `#A3AAAD`.
- **Black mode:** unchanged.

**Layout:** a single left-aligned column with 20 dp margins. The order follows the questions you ask mid-set:

```
←  24:13                         🔒  Finish(hold)  ⋮
Barbell bench press
●●○○  Set 3 of 4
Last time 57.5 kg × 8, 8, 7

 [–]       57.5        [+]
           kg · 15 + 2.5 + 1.25 per side
 [–]         8         [+]
           reps
RPE  – 6 7 7.5 8 8.5 9 9.5 10      (one compact row)
[Warm-up]  [██████ Done ██████]     (full width, 64 dp tall)

Up next  Pullups  3 × 10       [all]
Sets done   1  57.5 kg × 8   ✎
How to ▸
```

While resting, the countdown replaces the entry block at 96 sp, with three equal buttons underneath: pause, +30 s, skip.

## Principles
- Each fact appears once: the exercise name is shown only in the header.
- The two numbers get the space. RPE, warm-up and other secondary controls shrink.
- Reps get −/+ steppers like weight, so you can log a set without typing.
- Sets are a real sequence, so the set dots are justified. No other numbering or ornament.
- Motion is limited to responses to your own actions.

## Checked against generic defaults
- **Not cream and serif:** the light theme is cool chalk.
- **Not near-black with one neon accent:** the accent is yours and used sparingly.
- **No all-caps eyebrows, middle-dot meta strings or monospace labels.** I first wrote the exercise name in all caps; I changed it to sentence case in narrow bold, because all caps is a template tell.

## Scope of this pass
Shared theme (font, text theme, neutrals) and the active workout screen: header, set entry, rest, queue strip and logged sets. Other screens inherit the font and neutrals now and get their own pass later.

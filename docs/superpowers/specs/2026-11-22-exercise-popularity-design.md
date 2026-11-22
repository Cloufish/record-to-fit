# Exercise popularity rating & sort (small change)

Date: 2026-11-22 · Status: approved by owner (2026-11-22)

**Intent:** make the 876-exercise Library (and the routine exercise picker that shares it) show the exercises the owner is most likely to want first — their own regulars, then well-known gym staples.

**Goals:**
- General popularity ★1–5 for every exercise, bundled in the app:
  - Curated list of ~150 staples by library id: ★5 big basics (e.g. barbell bench press, back squat, deadlift, overhead press, pull-up, barbell/dumbbell row, lat pulldown, dips, lunges, hip thrust…), ★4 common accessories (curls, lateral raises, leg press, cable flyes, triceps pushdown, leg curl/extension, calf raise, face pull, plank…).
  - Everyone else by rule, max ★3: start 2; +1 for common equipment (barbell, dumbbell, cable, machine, body only, kettlebells); +0 strength/powerlifting/olympic weightlifting; −1 plyometrics; −1 strongman, stretching, cardio; −1 expert level; clamp 1–3.
  - Custom exercises: ★3.
- Personal usage = number of distinct workouts in the last 90 days that contain at least one non-warm-up set of the exercise.
- Sort "Most popular" (default): usage desc → ★ desc → name A–Z. Alternative "A–Z". Choice remembered (settings).
- Rows show ★ rating and "Used N×" when N > 0.
- Same sort in the routine builder's exercise picker; filters and search unchanged (sort applies to the filtered result).

**Non-goals:** manual user rating; online popularity data.

**Anti-goals:** sorting making the list noticeably slow; changing filter results.

**Approaches:**
| Approach | Trade-off | Outcome |
|---|---|---|
| Curated asset + pure rule + usage query, combined sort | Works offline from day one, personalises over time | **Chosen** (owner: "both") |
| General popularity only | No personalisation | Not chosen |
| Personal usage only | Useless until history exists | Not chosen |

**Decided how:** curated scores in `assets/exercises/popularity.json` (`{"<id>": 5|4}`), loaded at startup; rule as a pure Dart function; usage via one grouped query over WorkoutSets ⨝ Workouts for the last 90 days, exposed as a reactive provider.

**Left to the builder:** exact curated id list (must use ids that exist in exercises.json; test enforces), row layout.

# Workout screen, live notification & library categories

Date: 2026-11-26 · Status: approved by owner (2026-11-26)

## Intent and the why
Make the workout screen self-sufficient (see how to do the exercise without leaving it), make rest discipline explicit (no logging during rest), keep the timer visible while the owner watches technique videos in YouTube, and surface warm-up / cool-down exercises in the Library.

## Goals
1. **Library category visible** — every Library row shows the category (Strength, Stretching, Plyometrics, Cardio, Powerlifting, Olympic weightlifting, Strongman), plus "Warm-up" / "Cool-down" tags where they apply, e.g. "Stretching · Cool-down".
2. **Warm-up & cool-down in the Library**
   - The default Library filter shows **all** categories (stretching and cardio no longer hidden by default).
   - Two quick filter chips at the top: **Warm-up** and **Cool-down**.
   - Warm-up = all cardio exercises + dynamic mobility moves; Cool-down = static stretches and foam rolling (SMR). An exercise may be in both.
   - Classification: a bundled tag list (`assets/exercises/routine_phase.json`: id → ["warmup"], ["cooldown"] or both), generated once by a name-based rule (warm-up keywords such as circles, swing, rotation, jumping jack, high knee, march, skip, dynamic, walk, jog; stretching default = cool-down; "SMR" / foam roll = cool-down) and then hand-checked. Custom exercises have no tags.
   - These exercises can be added to routines like any other; most are timed holds (default 30 s).
3. **Exercise info during a workout** — the active workout screen has a collapsible **"How to"** card for the current exercise: the exercise pictures, the instructions, and the **"Search on YouTube"** button. It is **expanded on the first set of each exercise and collapsed afterwards**; if the owner toggles it, that choice is kept for the rest of the workout. (My call.)
4. **No logging during rest**
   - While a rest countdown is running (or paused), the weight/reps (or seconds) fields are **locked** (greyed, not editable) and the **Done** button is hidden; the rest panel shows ⏸ / +30 s / **Skip**.
   - When the rest reaches zero, or the owner taps Skip, the fields unlock with the pre-filled values (same pre-fill/progression rules as today) and the phone buzzes (existing alarm).
   - Controller during rest: **Complete set is ignored** (snackbar "Resting — 1:24 left"); +30 s, Skip and Pause/Resume work; Undo last set works.
   - **Workout clock**: the header shows elapsed time since the workout started (⏱ 23:41), counting up continuously, survives resume (based on the stored start time).
5. **Live notification while in another app** — the ongoing "Workout in progress" notification shows a **live, system-ticking timer**:
   - during rest: a countdown to rest end — "Rest · Bench Press set 3 next" with the time ticking down;
   - between sets: the workout clock counting up — "Bench Press · set 2 of 4".
   - It updates on every state change (rest start / +30 s / pause / skip / set logged / exercise change / finish), is visible on the lock screen and in the shade, and taps open the workout screen.
   - The rest-end alarm (sound + vibration, id 1) is unchanged.

## Non-goals
Floating overlay window; per-set stopwatch; editing values from the notification; notification action buttons (could come later).

## Anti-goals
- A set logged while rest is running (by tap or controller).
- The notification countdown freezing or drifting when ColorOS throttles the app.
- Fields staying locked after rest ended (e.g. after the app was backgrounded through the end of rest).

## Constraints
Same as the main spec: Android 16 on the OPPO/ColorOS, offline, existing notification id ranges (rest alarm 1, service notification 500, reminders 1000–1999).

## Approaches considered
| Approach | Trade-off | Outcome |
|---|---|---|
| Android chronometer notification (`usesChronometer`, countdown with `when` = rest end, or count-up from workout start) | System ticks it; keeps working when the app is frozen; no battery cost; less flexible text | **Chosen** |
| App updates the notification text every second | Flexible text, but freezes/jumps when ColorOS throttles the app in YouTube | Ruled out |
| Floating overlay window | Always visible, but needs "display over other apps" and ColorOS often hides it | Ruled out by owner |

## Decided parts of the how
- The service notification (id 500) itself carries the chronometer, so there is one notification, not two. If the foreground-service plugin can't set chronometer fields, the builder may move the foreground service to `flutter_local_notifications`' Android `startForegroundService` with the same id and channel — keeping one notification.
- Lock state derives from the rest controller's state + wall clock (not a widget timer), so returning from the background after the rest ended shows unlocked fields immediately.

## Settled after builder review (my calls)
- **Library and routine picker behave the same** (shared browser): all categories by default, Warm-up/Cool-down chips in both. The popularity sort keeps staples above stretches, so routine building isn't flooded.
- **Chips combine:** a chip is ANDed with muscle, equipment and search; selecting a chip overrides the category filter (so a cardio warm-up shows even if cardio is deselected); both chips selected = either. Custom exercises have no tags, so they don't appear while a chip is on.
- **What locks:** every logged set that starts a rest locks the fields (warm-up sets included). Rest of 0 s → no lock. **After the last planned set of the whole workout, no rest starts** — the screen shows Finish instead.
- **What still works during rest:** switching/skipping/adding exercises, Finish, the How-to card, and editing already-logged sets in History. Only logging a new set is blocked.
- **Rest end:** when the wall clock passes the rest end, the rest state ends by itself (no tap needed) and the fields unlock; this is evaluated on every tick and on app resume.
- **Rest survives app restart:** the rest end time (or remaining time when paused) is persisted with the workout; after a process kill the screen reopens with the correct remaining rest (or unlocked if it already ended).
- **Notification when not a live countdown:** paused rest → static text "Rest paused · 0:45 left"; between sets → workout clock counting up from the workout's stored start time (keeps running until Finish). Ad-hoc workouts without a planned set count show the exercise name only ("Next: Bench Press").
- **Implementation risk:** the builder first spikes whether the current foreground-service plugin can set chronometer fields; if not, it moves the foreground service to `flutter_local_notifications`' `startForegroundService`, keeping the specialUse type, wake lock and id 500, and verifies the merged manifest.

## Left to the builder
Exact keyword list and the hand-check of the tag list; layout of the How-to card; notification wording beyond the examples.

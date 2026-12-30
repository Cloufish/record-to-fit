# Routines

[Guide](README.md) › Routines

A routine is a workout you repeat: a list of exercises with sets, targets and
rest. Create one with **+** on the **Routines** tab.

- [Routine settings](#routine-settings)
- [Adding exercises](#adding-exercises)
- [Editing an exercise](#editing-an-exercise)
- [Editing several at once](#editing-several-at-once)
- [Linked routines](#linked-routines)
- [Muscles per week](#muscles-per-week)
- [How the time estimate works](#how-the-time-estimate-works)

<p>
  <img src="../images/screen-routines.png" width="24%" alt="Routines tab with four routines, each with a colour, time estimate and Start button">
  <img src="../images/screen-routine-editor.png" width="24%" alt="Editing Push day: name, colours, times per week, a linked warm-up and five exercises">
  <img src="../images/screen-routine-item.png" width="24%" alt="Editing one exercise: sets, target reps, target weight and rest">
  <img src="../images/screen-batch-edit.png" width="24%" alt="Editing two selected exercises at once">
</p>

## Routine settings

Tap a routine to open it. Changes save as you make them.

| Setting | What it does |
|---|---|
| **Name** | Shown on the calendar, in history and in reminders |
| **Colour** | Marks the routine on the calendar |
| **Move to the next free day if missed** | On by default. Turn it off for routines you'd rather drop than catch up on. See [Missed workouts](planning.md#missed-workouts) |
| **Times per week** | 1 to 7. Used for the [muscles per week](#muscles-per-week) count. It does not put the routine on the calendar; the [weekly plan](planning.md#weekly-plan) does |

The bin icon deletes the routine. Past workouts are kept.

If you edit a routine during a workout, the running workout does not change.

## Adding exercises

Tap **Add exercise** to search the library. Tapping an exercise opens its page
with an **Add** button, so you can check it first. If it is already in the
routine, the app asks before adding it again.

Drag the handle on the right to change the order. **×** removes an exercise.

## Editing an exercise

Tap an exercise to set:

| Field | Notes |
|---|---|
| **Reps / Seconds** | Count reps, or hold for time |
| **Sets** | Working sets, without warm-ups |
| **Target reps** | Optional. Progression hints need it |
| **Target weight** | Optional. Suggested the first time you do the exercise |
| **Rest (seconds)** | Rest after each set of this exercise. 0 means no rest |

## Editing several at once

1. Press and hold an exercise, then tap the others you want. The first icon in
   the top bar selects all of them.
2. Tap the pencil.
3. Fill in only what you want to change. A blank field keeps each exercise's own
   value.

This is the quickest way to give a whole routine the same rest.

## Linked routines

**Add routine block** puts one routine inside another. Use it for a warm-up or
stretch that several routines share: edit it once and it changes everywhere.
When you start the workout, its exercises run in that place.

- A linked routine can't contain another linked routine.
- Its page shows where it is used.
- Tap the block to open the routine it links to.

## Muscles per week

At the bottom of the editor, **Muscles per week (all routines)** adds up the sets
you plan for each muscle group: sets × times per week, across every routine.
Main muscles count fully, assisting muscles half.

- **✓** you reach your target
- **⚠ low** some sets, but below the target
- **⚠ missing** no sets at all

Change the targets in [Settings](settings.md#muscle-targets). To see what you
actually trained, use [Muscle balance](progress.md#muscle-balance).

## How the time estimate works

The app adds up the time for each set, the rests between sets and one minute for
every change of exercise. It then adjusts the result to your own pace, using
your last 5 workouts of that routine.

A new routine borrows the pace from your other workouts. If you haven't trained
yet, the estimate uses the **Time per set** from
[Settings](settings.md#routine-estimate) without adjusting it.

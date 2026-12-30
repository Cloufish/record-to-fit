# Logging a workout

[Guide](README.md) › Logging a workout

- [Starting](#starting)
- [Logging a set](#logging-a-set)
- [What gets filled in](#what-gets-filled-in)
- [Timed sets](#timed-sets)
- [Rest timer](#rest-timer)
- [Moving around](#moving-around)
- [Fixing a set](#fixing-a-set)
- [Finishing](#finishing)
- [History](#history)
- [Locking the phone to the app](#locking-the-phone-to-the-app)
- [Using a gamepad](#using-a-gamepad)

## Starting

You can start from three places on the **Workout** tab:

- **Today's card**, when a routine is planned.
- **Start** next to any routine in the list.
- **Start empty workout**, to add exercises as you go. They begin with 3 sets
  and 90 seconds of rest.

Only one workout runs at a time. If you close the app halfway, it offers
**Resume** or **Discard** the next time you open it. Every set is saved the
moment you log it.

## Logging a set

<p>
  <img src="../images/screen-workout.png" width="32%" alt="Barbell row: set 1 of 4, last time's sets, weight and reps steppers, effort scale and Done button">
  <img src="../images/screen-workout-more.png" width="32%" alt="Further down the same screen: the How to card with its drawing and steps, then the sets done so far">
  <img src="../images/screen-rest.png" width="32%" alt="Rest timer counting down, with pause, plus 30 seconds and skip">
</p>

- **Weight** changes by 2.5 kg or 5 lb with **−** and **+**. Tap the number to
  type any value.
- **Reps** change by one.
- **Reps | Seconds** switches a set between counting and timing, for example
  for a plank. Time changes in 30-second steps. The timer for these sets
  [starts by itself](#timed-sets).
- **RPE** is how hard the set felt, from 6 to 10. A 10 means you had nothing
  left; an 8 means about two more reps. It is optional and never filled in for
  you.
- **Warm-up** marks the set as a warm-up. Warm-ups don't count towards records,
  volume or your planned number of sets.
- **Done** saves the set and starts the rest.

The weight field has a different meaning for some exercises:

| Set type | What you enter |
|---|---|
| Weight × reps | The weight you lift |
| Bodyweight reps | **Added weight**, such as a belt. Leave it at 0 for none |
| Assisted | **Assistance**, the weight that helps you. Lower is better |
| Timed | Minutes and seconds |

For barbell and EZ bar exercises, the line under the weight shows the plates to
load on each side. If your plates can't make the weight, it shows the closest
lighter one. Set your bars and plates in
[Settings](settings.md#plate-calculator).

## What gets filled in

The app suggests weight and reps for each set, in this order:

1. The same set number from the last time you did this exercise.
2. Otherwise, the last working set from that day.
3. Otherwise, the target in the routine.

After your first working set, the weight carries over from the set before.

**Progression hints.** If you did all planned sets last time and every one
reached the target, the app suggests a small step up and says why, for example
"↑ +2.5 kg — you hit 4 × 8 last time".

| Set type | Step |
|---|---|
| Weight × reps | One weight step, 2.5 kg or 5 lb unless you change it |
| Bodyweight reps | One more rep |
| Timed | 5 seconds more |
| Assisted | One weight step less assistance |

Cardio gets no hints. You can change the step or turn hints off in
[Settings](settings.md#progression).

## Timed sets

<img src="../images/screen-set-timer.png" width="260" align="right" alt="Plank, set 1 of 3: 0:32 left on the timer, with pause, Restart and Done">

Sets counted in seconds run without a tap, so you don't need to reach for the
phone in the middle of a plank or a stretch:

1. **Get ready** counts down 10 seconds, or 5 straight after a rest. **Start now**
   skips the wait.
2. The phone vibrates and the time you set starts to run.
3. When it is up, the phone vibrates again, the set is saved and the rest starts.
   After the rest, the next timed set begins the same way.

- **Pause** stops either countdown. While **Get ready** is paused, you can also
  enter a time and log the set with the usual **Done**.
- **Done** ends a running set early and saves the time you managed.
- **Restart** goes back to **Get ready** without saving anything.
- **Get ready** waits while you type, or have a menu, another screen or another
  app open. It starts over if you change the time.
- A set that is already running keeps going with the screen off or another app
  open. The countdown shows on the lock screen.
- Going to another exercise stops the timer without saving the set.
- Nothing starts if the set has no time yet, for example the first time you do an
  exercise that isn't in a routine.

The effort (RPE) stays empty unless you pick it before the set starts. Tap the set
under **Sets done** to add it later. The start and end also play a sound if
[Sound at rest end](settings.md#rest-timer) is on.

## Rest timer

Rest starts after every **Done**, except after the last set of the workout or
when the exercise has no rest. Each exercise has its
[own rest time](routines.md#editing-an-exercise).

- **Pause**, **+30 s** and **Skip** are on the rest panel.
- You can't log the next set until the rest ends or you skip it. You can still
  fix earlier sets.
- When it ends, the phone vibrates and shows "Rest over" with the next
  exercise. Turn on a sound in [Settings](settings.md#rest-timer). It plays
  through your headphones if they are connected.
- The timer keeps running with the screen off or the app closed. A notification
  shows the countdown on the lock screen, then "GO" with the next set.

If the alarm is late or silent, see [Phone setup](../phone-setup.md).

## Moving around

- **Up next** shows the following exercise. Tap it to go there, or open the
  arrow to see every exercise and jump to one.
- **How to** has a moving drawing, the muscles worked, written steps and a
  YouTube search. It is always open. Tap its title to hide it: the app remembers
  that for this exercise until you open it again.
- The **note** under the exercise name belongs to the exercise, not to the day.
  Use it for grip, seat height or a reminder.
- The **⋮ menu** has **Skip exercise**, **Add set**, **Add exercise**,
  **Go to exercise** and **Discard workout**.

Changes you make here apply to this workout only. The routine stays as it is.
The screen stays on while a workout is open.

## Fixing a set

Tap the set under **Sets done**, at the bottom of the screen, to change or delete it. This also works during a
rest. After the workout, open it in [History](#history) and tap the set.

## Finishing

<img src="../images/screen-summary.png" width="260" align="right" alt="Workout summary: 58 minutes, 16 sets, 6,090 kg, 60 kg more than last time and three new bench press records">

**Hold** the **Finish** button; a tap is not enough, so you can't end a workout
by accident. If you logged nothing, the app offers to discard the workout.

Streak milestones and new [achievements](progress.md#achievements) appear
first, then the summary:

- time, sets and volume, compared with the last time you did this routine
- new records
- your best set for each exercise
- a **Note** about the day. It is included when you
  [export your training for Claude](data.md#export-for-ai-analysis)

If you use the [webhook](data.md#webhook), the workout is sent when you close
the summary.

<br clear="both">

## History

<img src="../images/screen-workout-detail.png" width="260" align="right" alt="A past workout with its note and every set">

**Workout → History** lists every finished workout. You can also tap a day in
the calendar. Inside a workout you can:

- tap a set to change it, or **×** to delete it
- add or change the note
- open the **summary** again
- **change the date**, if you logged it on the wrong day
- **delete the workout**

Records, charts and streaks update with your changes.

<br clear="both">

## Locking the phone to the app

The padlock at the top keeps the phone on the workout, so nobody else can open
your messages between sets. It uses Android's app pinning.

1. Turn on **App pinning** in your phone's security settings, along with
   **Require password to unpin**. The app shows these steps if pinning is off.
2. Tap the padlock during a workout, or turn on **Lock phone to app during
   workouts** in [Settings](settings.md#workout-lock) to do it every time.

Unlocking needs your fingerprint, face or phone PIN. So does finishing the
workout, discarding it or opening YouTube while locked. Your phone needs a
screen lock for this to protect anything.

## Using a gamepad

Any Bluetooth controller that works as a gamepad or keyboard can log sets.

| Action | Default button |
|---|---|
| Complete set | A |
| Add 30 s rest | B |
| Skip rest | Not set |
| Pause / resume rest, or a timed set | Not set |
| Undo last set (press twice within 3 seconds) | Not set |

Change them in [Settings → Controller buttons](settings.md#controller).

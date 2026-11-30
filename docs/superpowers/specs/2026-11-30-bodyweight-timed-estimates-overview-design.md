# Bodyweight load, reps/seconds switch, learned duration estimates, isometric volume, past weeks in Overview

Date: 2026-11-30 · Status: draft for owner approval

## Intent and the why
The owner trains a lot of calisthenics and isometrics. Today those count as **0 kg**, so the muscle volume, the Overview and the records under-report the owner's real training. The routine duration estimate came in about 46 % short (estimated ≈ 2 h 09, real 188 min). The Overview only shows the current week in full. The owner wants the numbers to reflect what they actually did and how long it actually takes, measured only against their own data.

## Goals
1. **Bodyweight load.** For bodyweightReps sets, the load is `share × body weight + added weight`. For assisted sets, it is `share × body weight − assistance`, floored at 0. `share` is per exercise (owner's choice), and body weight is the latest "Body weight" measurement on or before the set's day.
2. **Reps | Seconds switch** in both places (owner's choice):
   - **Routine editor:** each routine line gets a toggle, defaulting to the exercise's own set type. For example, a plank can be 3 × 45 s in one routine and 3 × 20 reps in another.
   - **During a workout:** the same toggle on the set entry. It changes how that exercise is logged for the rest of this workout only, and does not change the routine or the exercise.
3. **Learned duration estimate** (owner's choice, approach 1). After each finished routine workout, the app stores the ratio of real duration to the estimate made at start. A routine's estimate is then the base estimate × the median ratio of its last 5 runs. A routine with no runs yet uses the median over all routines' last runs, or no scaling if there is no history at all. The text reads "≈ 3 h 08 min · based on your last 5 workouts", or "· based on your other workouts". The base formula also gains a **1-minute changeover per exercise**, so new routines start closer to reality.
4. **Isometric volume.** Timed holds (timed sets whose exercise is not cardio or stretching) still count as sets, as they do today. They also add kg volume of `share × body weight × seconds ÷ 3`, treating 3 seconds as one rep, plus `added weight × seconds ÷ 3` when weight is logged. A 45 s plank at 80 kg × 65 % counts like 52 kg × 15.
5. **Past weeks in Overview.** Tapping a week bar selects that week, and the "This week" summary, body map and "by muscle" list switch to it. The heading becomes "Week of 3/11". A "Back to this week" chip returns to the current week, and the selected bar is highlighted.

## Non-goals
Population-norm shares from research tables. Editing past sets' set type in bulk. Predicting duration from per-exercise timing. Shares for weighted exercises (barbell and dumbbell sets keep load = logged weight).

## Anti-goals
- A missing body weight must not wipe out existing numbers. It falls back to today's behaviour (added weight only) and shows a gentle hint, not zeros or errors.
- One unusual workout (an abandoned session left running overnight) must not wreck the estimate. Use the median, and ignore ratios outside 0.5–3.
- Timed sets must never appear as reps in charts or records.

## Constraints
- Offline. Weights are stored in kg. Riverpod and drift. UI imports material_ui.
- **Schema:** the routine-line set type needs a nullable `setType` column on `routine_exercises`. Task 49 (RPE) already makes the first real drift migration, v1→v2. This column goes into the **same v2 migration**, so there is one migration and not two. Backup and restore must accept old backups without the column.
- `workout_sets.setType` already exists per set, so the in-workout toggle needs no schema change.
- Shares and estimate snapshots live in the settings table (key/value), which the generic backup already includes.

## Approaches considered
| Topic | Options | Chosen |
|---|---|---|
| Bodyweight share | Full body weight for all · **a share per exercise** | Share per exercise (owner) |
| Where reps/seconds switch lives | Routine editor · Workout · **Both** | Both (owner) |
| Duration accuracy | **Learn ratio from own history** · fixed changeover setting | Learn from history (owner), plus a 1-minute changeover in the base |
| Isometric kg | Sets only (today) · seconds shown separately · **convert hold time to rep-equivalents** | Rep-equivalents (proposed by me, not objected to) |
| Past weeks | Tooltip only (today) · **tap selects week, whole view follows** | Tap selects week |

## Decided details
### Shares
- Defaults come from a built-in keyword table matched on the lowercased exercise name, first match wins:
  - knee push-up 50 %, push-up 65 %
  - pull-up / chin-up / dip / muscle-up 100 %
  - inverted row 60 %
  - pistol 85 %
  - squat / lunge 70 %
  - sit-up / crunch 30 %
  - everything else 70 %
- The owner can change the share on the exercise page, next to Set type (0–100 %, step 5). It is stored as `bw.share.<exerciseId>`.
- It applies to bodyweightReps and assisted sets, and to timed holds (goal 4).
- Body weight is the latest active-or-hidden "Body weight" measurement (the seeded `isBodyWeight` type) on or before the set's local day. If none exists on or before that day, the earliest later one is used. If there is none at all, the fallback is the anti-goal behaviour, with the hint "Log your body weight to count bodyweight exercises" on the Overview and muscle volume screens.
- The load feeds:
  - muscle volume (kg)
  - Overview volume
  - the workout's total volume
  - the exercise charts' volume-type metrics and the Records' best set volume
- "Heaviest weight" and "One rep max" for bodyweight exercises keep using the added weight, so the owner's PR history doesn't jump.

### Reps | Seconds
- The routine line's `setType` is null, meaning "use the exercise's type", or one of the enum values. The toggle switches between the rep type (the exercise's own rep-based type: weightReps, bodyweightReps or assisted) and timed. Target fields swap between reps and seconds, and the old target value is kept on the row so toggling back restores it.
- A workout started from a routine seeds each exercise's set type from the routine line. The set-entry toggle changes the in-memory type for that exercise in this workout. Sets already logged keep their stored type.
- Charts, records and metrics group by each set's own `setType`. An exercise's chart offers metrics for every set type it has data for, with the exercise's default set type selected first.

### Learned estimate
- At workout start from a routine, the base estimate (seconds) is stored as `estimate.snap.<workoutId>`. At finish, the ratio `actual / base` is stored as `estimate.ratio.<routineId>`, a JSON list of the last 5 values, if the ratio is between 0.5 and 3. The snapshot key is then deleted.
- The displayed estimate is `base × median(ratios)`, and the label says which data it used.
- The base formula is the existing formula + 60 s × (number of exercises − 1).

### Overview past week
- The selection is in memory only. It resets to the current week when the screen is reopened or when the range changes so that the selected week is no longer in it.
- The body map, the summary numbers and the "by muscle" list all use the selected week's sets. Tapping "by muscle" opens the muscle volume screen for that week.

## Settled after builder review (my calls)
1. **Order.** Task 49 (RPE) lands first and owns the v1→v2 migration. This work adds `routine_exercises.setType` to that same v2 step if it hasn't shipped yet, or to a v3 if it has. Either way it is an additive nullable column.
2. **Which holds count.** The test is `exercises.category` (an existing column): timed sets of category `cardio` or `stretching` get no isometric volume. `MuscleSet` gains `category`, `setType`, `seconds`, `addedKg` and `loadKg`.
3. **Where the load is resolved.** In the provider/repo layer. A pure `effectiveLoadKg(set, share, bodyWeightKg)` lives in the domain and is unit-tested. Providers look up the share and the body weight for the set's day and hand the domain precomputed `loadKg`. Domain functions stay pure. Heaviest weight and 1RM keep using `addedKg`.
4. **Estimate snapshot.**
   - Only workouts started from a routine count.
   - The snapshot is the routine as it was at start.
   - Actual time is `finishedAt − startedAt`, and the 0.5–3 guard drops overnight leftovers.
   - The fallback is the median of all stored ratios pooled across routines.
   - The stored ratio list is deleted when its routine is deleted.
5. **Backfill.** A one-time, idempotent job seeds each routine's ratio list from its last 5 finished workouts, using the routine's current lines as the base. This is an approximation, but it means the owner's existing history works on day one.
6. **What the toggle switches to.** A rep-based exercise switches to timed. A timed exercise (for example a plank) switches to `bodyweightReps`.
7. **Return type.** `estimateRoutineSeconds` is joined by `learnedEstimate(...)`, which returns `(seconds, source)`, where source is own, others or none. Every place that shows an estimate today (the routine list and the routine editor) shows the learned value and its label.
8. **Past-week scope.** Only the summary numbers, the body map and the "by muscle" list follow the selected week. The bar chart itself is unchanged.
9. **Charts.** Timed metrics already exist from Task 45 (longest hold and related ones). When an exercise has sets of more than one type, a small chip row selects the set type, and the metric chips change with it.

## Left to the builder
The spelling variants in the keyword table (for example "pullup" and "chin up"), timezone handling for "local day", and cleanup of stale settings keys, plus the exact UI of the share picker and the reps/seconds toggle, the highlight style of the selected bar, and how to wire the hint, all within these rules.

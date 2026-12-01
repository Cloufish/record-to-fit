# Linked routine blocks and automatic move of missed workouts

Date: 2026-12-01 · Status: draft for owner approval

## Part A — Linked routine blocks

### Intent and the why
The owner wants to build a routine such as "Warm-up" or "Cool-down" once and reuse it inside other routines (Push, Pull, Legs…), keeping it in sync. Today a routine is a flat list of exercise lines, so the warm-up has to be copied into every routine by hand and drifts out of date.

### Goals
1. A routine line can be a **block** that links to another routine. It can sit anywhere in the order: top, middle or bottom.
2. In the routine editor a block reads `🔗 <name> · N exercises · ≈ M min`, with drag to reorder, tap to open the linked routine's editor, and remove. "Add" offers **Exercise** or **Routine block**. The block picker lists routines that contain no blocks themselves, never the routine being edited.
3. **Linked:** editing the linked routine changes every routine that uses it, including its exercises, targets, reps/seconds type and rest.
4. When a workout starts, the block **expands** into its exercises, in order, with the linked routine's targets, as if they were the parent's own lines. In the active workout queue, a small group label (the block's routine name) appears above its exercises.
5. The routine estimate includes the block's exercises. The block's lines plus the parent's own lines form one list for the changeover count. The learned ratio (Task 58) applies to the parent routine as a whole.
6. A routine used as a block can still be started on its own, planned on the calendar and edited as usual.

### Non-goals
Per-parent overrides of a block's lines (changing the warm-up only inside Legs). Blocks inside blocks. Copy-in (pasting a routine's exercises). Separate warm-up/cool-down slots.

### Anti-goals
A cycle or self-reference that hangs the app. Deleting a routine silently breaking other routines. Any change or loss of existing routines when the update installs.

### Decided details
- **Storage.** A new table `routine_blocks`:
  - `id`
  - `routineId` → routines, cascade delete
  - `position`
  - `blockRoutineId` → routines, cascade delete

  Positions are shared with `routine_exercises.position` in one ordering per routine: the editor and the workout merge both lists by position. This is an additive schema step (v4: `createTable`). Existing rows are untouched. Backups export and import the new table, and old backups restore with no blocks.
- **Depth one.** A routine that contains blocks cannot be added as a block. A routine that is used as a block cannot gain blocks of its own: the editor hides "Routine block" for it, with a note "Used inside Push, Legs". This makes cycles impossible.
- **Deleting a linked routine:** a confirm dialog says "Warm-up is used in Push and Legs. Delete it and remove it from those routines?" On confirm, cascade removes the blocks.
- **Empty linked routine:** the block shows "· 0 exercises" and contributes nothing at workout start.
- **Workout snapshot:** expansion happens once at start. Editing the warm-up mid-workout doesn't change the running workout. History stores only logged sets, as today.
- **Plan and calendar:** unchanged. The calendar shows the parent routine's name.
- **Achievements:** the "warm-up + cool-down in one workout" achievement keeps working from the logged exercises' phase tags. Nothing changes.

## Part B — Missed workouts move to the next free day

### Intent and the why
When the owner misses a planned workout, it shouldn't just be lost. The app moves it to the next free day by itself, with no streak penalty the first time.

### Goals (owner-approved)
1. **When:** at the first app open or resume after a planned day passed without a workout and its grace day is over. If the owner trained on the next day (grace), nothing moves.
2. **Where:** the first unplanned day from today on, today included. Other planned days are never shifted.
3. **No penalty, once:** the source day becomes a neutral "moved" day, exactly like a manual move today. The target becomes a normal planned day. If that is missed too, it is a normal ✗ and is never auto-moved again.
4. **Notice:** a SnackBar "Push moved to Thu 4/12 (missed Tue 2/12)". With several moves, one combined message: "2 missed workouts moved — see calendar". The calendar shows the existing "moved" marks, and undo or re-move works from the day sheet as today.
5. **Several misses:** each moves in date order into the next free days. Only misses from the **last 7 days** count; older misses stay ✗.

### Decided details
- **Missed means all of these:**
  - The planned day is before today.
  - It has no workout of its own.
  - The grace rule didn't cover it: there was no leftover workout on the next day, and that next day is also before today.
  - It is not already skipped or moved.
  - It is not the target of an earlier auto-move.
  - Auto-move doesn't treat a day as missed while its grace day is still today.
- **"Target of an auto-move" marker:** the target's `day_overrides` row (kind 'planned') gets a way to tell it came from an auto-move, so goal 3's "once" holds. This could be a new nullable `movedFrom` date column (additive), or a settings key `automove.target.<date>`. Left to the builder, but it must survive backup/restore.
- **The move itself:** it reuses the move logic of `PlanRepo.moveDay`, but allows a past source day. It writes the same 'skip' + moved=true override on the source and a 'planned' override with that routine on the target, in one transaction. The routine id is the source day's planned routine.
- **Side effects:**
  - Reminders are rebuilt after moves.
  - Streak and calendar providers refresh.
  - The reconcile runs at most once per app day: settings `automove.lastRun` holds the date. It must be idempotent, so running it twice never moves a day twice.
- **Setting:** "Move missed workouts to the next free day", default **on**, in Settings next to the plan options.

6. **Choosing routines (owner request, 2026-12-01).**
   - Each routine has a switch in the routine editor, "Move to the next free day if missed", default on. It is stored as `automove.routine.<id>` = 'false' when off.
   - A miss moves only when the global setting and the routine's switch are both on. A routine with the switch off stays ✗ when missed.
   - Stale keys of deleted routines are cleaned up.

### Non-goals
Shifting the whole schedule forward. Moving into days that already have a planned routine. Background jobs while the app is closed. Moving days older than 7 days.

## Settled after builder review (my calls)
### Part A
1. **Resume keeps the snapshot.**
   - At workout start, the expanded list is stored in settings as `workout.expansion.<workoutId>`. It is JSON: per item, its exerciseId, its targets, the effective set type, its rest, and its group, meaning the block routine's name or null.
   - `resume()` uses that snapshot when present, so logged sets keep matching by `exerciseOrder` and group labels survive a restart.
   - The key is deleted on finish and on discard.
   - Workouts started before the update have no snapshot and resume exactly as today.
   - Nothing changes on `workout_sets`.
2. **Counts:** a routine's "N exercises" and its estimate include the exercises that come through its blocks. The check "which routines use this exercise" is unchanged; the exercise is still found in the linked routine itself.
3. **No duplicates:** the same routine can't be linked twice in one parent. The picker hides routines already linked, and `(routineId, blockRoutineId)` is unique.
4. **Deleting a routine** that is both planned on the calendar and used as a block keeps today's plan handling. Only the block part is new, as in the confirm dialog above.
5. **History, last weights and PRs** work per exercise as today. `workouts.routineId` records the parent routine only.

### Part B
6. **"Missed" comes from the existing streak logic.** `computeStreak` marks a day as `missed` after grace matching. Misses are processed oldest first, and the marks are recomputed after each move, so a move can't confuse the next day's grace.
7. **A free target day is all of these:**
   - nothing planned after overrides
   - no skip or moved override of its own
   - no workout already logged that day
   - for today: today is eligible only if no workout has been logged today
8. **First run:** the feature records `automove.since`, which is the date it was first switched on. Only misses on or after that date are moved, and still only within the last 7 days, so the update never moves old misses by surprise. `automove.lastRun` is written only while the setting is on, so switching it on mid-day takes effect right away.
9. **Edge cases:**
   - Misses before the first plan version have no planned day, so nothing moves.
   - A planned day whose routine was deleted is skipped silently.
10. **The "auto-move target" marker** is a settings key `automove.target.<date>`, which survives backup and the override helpers.
    - A manual re-move of an auto-moved target carries the marker to the new date, so it still moves only once.
    - Undoing the target (clearing its override) removes the marker.

## Approaches considered
| Topic | Options | Chosen |
|---|---|---|
| Embedding | **Linked block** · copy-in · fixed warm-up/cool-down slots | Linked block (owner) |
| Miss handling | Automatic, the miss still counts · **automatic, no penalty once** · ask each time | Automatic, no penalty once (owner) |
| When to move | Background job at midnight · **on app open/resume** | On open/resume: no background work, same effect when the owner looks |

## Left to the builder
The exact editor UI for blocks, and the queue group label styling.

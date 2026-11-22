# Add exercise to routine from Library (small change)

Date: 2026-11-22 · Status: approved by owner (2026-11-22)

**Intent:** while browsing the Library, add the exercise you're looking at to one of your existing routines without leaving the Library.

**Goals:** "Add to routine" on the exercise detail screen → pick a routine (or create a new one) → exercise appended with default targets → confirmation with a shortcut to edit the routine.

**Non-goals:** multi-select / long-press adding from the list; choosing targets in the picker (the routine editor does that).

**Anti-goals:** silently duplicating an exercise in a routine; archived exercises being addable.

**Approaches:**
| Approach | Trade-off | Outcome |
|---|---|---|
| Button on exercise detail + routine picker sheet, reusing `RoutineRepo.addExercise` | One place, reuses existing defaults/logic, small | **Chosen** |
| Long-press multi-select in the Library list | Faster for many, but duplicates the routine editor's picker | Not chosen |

**Decided how:**
- Detail screen action "Add to routine" (button below the images, plus an app-bar icon).
- Bottom sheet lists routines (name + exercise count) and "+ New routine" (name dialog → creates routine → adds exercise).
- Adds via `RoutineRepo.addExercise` (defaults: 3 sets, 10 reps or 30 s timed, rest 90 s, appended last).
- If the routine already contains the exercise: confirm "<Exercise> is already in <Routine>. Add again?".
- Snackbar "Added to <Routine>" with action "Edit" → opens that routine's editor.
- Hidden for archived exercises.

**Left to the builder:** exact widget layout; reuse of the Task 6 create-routine dialog.

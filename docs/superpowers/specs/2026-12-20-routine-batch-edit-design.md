# Batch edit of routine exercises

Date: 2026-12-20 · Status: approved by owner

## Intent
The owner wants to change parameters, starting with rest time, for several exercises in a routine at once instead of opening each line's edit sheet in turn.

## Goals
1. In the routine editor, **long-press** an exercise line to enter selection mode. In selection mode, tapping an exercise line toggles it. The app bar shows "N selected" with **Select all**, **Edit** and close (✕) actions. Back also leaves selection mode.
2. **Edit** opens a batch sheet with the fields Sets, Target reps, Duration (minutes + seconds), Target weight and Rest (seconds). Every field starts blank, and a blank field leaves its value unchanged.
3. **Set a value:** a filled field writes the same value to every selected line it applies to:
   - Sets and Rest go to every selected line.
   - Target reps goes to the selected lines logged as reps.
   - Duration goes to the selected lines logged as seconds.
   - Target weight goes to the selected lines with a weighted type (weightReps, assisted).

   A field is shown only if at least one selected line uses it. Each field's helper text says how many lines it changes when the selection is mixed.
4. Save writes all lines in one transaction, then leaves selection mode.

## Non-goals
Relative adjustments (+30 s), changing the Reps | Seconds type in a batch, batch remove, and editing lines inside linked routine blocks. Block lines are not selectable.

## Anti-goals
- A blank or invalid field must never overwrite stored values.
- One stray value must not change a line it doesn't apply to, for example a duration written onto a reps line.

## Approaches
- **Set a value** (picked): same as the single-line sheet and predictable.
- Adjust by an amount: keeps the differences between lines, but every field needs a +/− mode.
- Both: most flexible, most cluttered.

## Builder's calls
- Validation matches the single sheet: sets > 0, rest ≥ 0, reps > 0, seconds 0–59 with a total > 0, weight ≥ 0 in the user's unit.
- Selection is cleared when the selected lines disappear, for example after a removal from elsewhere.

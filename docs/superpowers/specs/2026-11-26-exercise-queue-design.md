# Exercise queue strip on the workout screen (small change)

Date: 2026-11-26 · Status: approved by owner (2026-11-26)

**Intent:** see at a glance what you're doing now and what's next, with pictures, without opening the menu.

**Goals:**
- Two-card strip at the top of the active workout screen: **Now** (current exercise: first image, name, "set N of M") and **Next** (next unfinished exercise after the current one in the same order the session advances, wrapping: first image, name, target "3 sets × 10" / "3 × 30 s" / "3 sets").
- Current is the last unfinished exercise → Next shows "Last exercise 🏁". All exercises finished → strip hidden (Finish is shown).
- Tap **Next** → go to that exercise (existing goToExercise; allowed during rest; lock unchanged).
- Tap the strip's expand affordance → bottom sheet listing all exercises in order with thumbnail, name, sets done/planned, ✓ when finished, current highlighted; tapping a row goes to it.

**Non-goals:** reordering from the queue; drag and drop.

**Approach:** one widget reading `workoutSessionProvider` state; next-exercise selection as a pure function shared with the session's advance rule (one definition). Images via `ExerciseImage` with small cacheWidth.

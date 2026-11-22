# Gamepad / controller support (small change)

Date: 2026-11-22 · Status: approved by owner (2026-11-22)

**Intent:** log sets and control the rest timer from a Bluetooth controller (e.g. 8BitDo Micro) while the phone sits unlocked with the workout screen open, so the owner doesn't have to touch the phone between sets.

**Goals:**
- Keep the screen awake while the active workout screen is open (may dim); restore normal behaviour when leaving it.
- Assignable actions: **Complete set** (same as tapping Done with the current pre-filled values → logs the set and starts rest), **+30 s rest**, **Skip rest**, **Pause/resume rest**, **Undo last set** (requires a second press within 3 s; first press shows "Press again to undo set N").
- Settings → "Controller": per action, "tap then press a button" learning; "Clear" per action; works for any key/button the controller sends (gamepad D-input/Android mode or keyboard mode). Defaults: A (`gameButtonA`) = Complete set, B (`gameButtonB`) = +30 s.
- Feedback on every handled press: haptic vibration + snackbar ("Set 2 logged · rest 1:30", "+30 s", "Rest skipped", …).
- Ignore a repeat of the same action within 600 ms; key-repeat events ignored; reuses the existing completeSet re-entrancy guard.
- Only active on the active workout screen; nowhere else.

**Non-goals:** screen-off/background capture (accessibility service); editing weight/reps from the controller; per-controller profiles.

**Anti-goals:** one press logging two sets; a press doing something outside the workout screen; accidental undo.

**Approaches:**
| Approach | Trade-off | Outcome |
|---|---|---|
| Flutter hardware key events on the active workout screen + wakelock | Simple, reliable, no permissions; requires screen on with app open (owner's usage) | **Chosen** |
| Android accessibility service capturing keys with screen off | Works in pocket, but complex, ColorOS restricts it, broad permission | Ruled out (not needed) |

**Decided how:** `wakelock_plus` for keep-awake; `HardwareKeyboard` handler (KeyDownEvent only) scoped to the active workout screen; mapping stored in SettingsRepo as logical key ids per action; Undo uses a new `WorkoutSession.undoLastSet()` (deletes the latest set of the workout, restores position, cancels rest).

**Left to the builder:** exact Settings layout; snackbar wording beyond the examples.

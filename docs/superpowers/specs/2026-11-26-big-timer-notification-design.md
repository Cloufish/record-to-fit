# Big timer in the workout notification (small change)

Date: 2026-11-26 · Status: approved by owner (2026-11-26)

**Intent:** read the rest countdown / workout clock at a glance from the notification shade and the lock screen while in YouTube.

**Goals:**
- The workout notification (id 500, channel `workout_service`) uses a custom layout: **first line = large system-ticking timer** (Android `Chronometer`: countdown to rest end during rest; count-up from workout start between sets), second line = normal-size text ("Rest · Next: Bench Press · set 3 of 4" / "Bench Press · set 2 of 4" / "Next: Bench Press" for ad-hoc).
- Collapsed view: timer large (≈ 28–32sp); expanded view: larger (≈ 40–48sp). Paused rest: static large "0:45 paused" (no ticking).
- **Lock screen:** notification and channel visibility PUBLIC, so the full content shows on the lock screen. README first-run setup + checklist: ColorOS Settings → Notifications → Lock screen → show content.
- Tap opens the app (resumes where it was; after a process kill the existing "Resume workout?" prompt appears).
- Ticking stays system-driven (works while the app is frozen). Rest alarm id 1, reminders and the foreground-service start path are unchanged.

**Non-goals:** status-bar chip (Android 16 Live Updates); notification action buttons.
**Anti-goals:** the timer freezing when the app is frozen; a second notification appearing; breaking the background-update fixes (updates must not call startForegroundService).

**Approach:** small native Kotlin piece in the app (method channel, e.g. `record_to_fit/workout_notification`) that builds the notification with `DecoratedCustomViewStyle` + `RemoteViews` (Chronometer with `setChronometer(base, format, started)` and `setChronometerCountDown`) and posts it via `NotificationManagerCompat.notify(500, …)` on the existing channel. The Dart `WorkoutNotificationPort.update` (and the delayed re-send after start) goes through this channel; the initial start still uses `flutter_local_notifications` `startForegroundService` (its default notification is immediately replaced by the re-send). Base time conversion: `base = SystemClock.elapsedRealtime() + (targetEpochMs − System.currentTimeMillis())`.

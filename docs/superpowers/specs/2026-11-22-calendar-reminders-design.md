# record-to-fit — Workout Calendar & Motivational Reminders (addendum)

Date: 2026-11-22
Status: approved by owner (2026-11-22)
Extends: `2026-11-22-record-to-fit-design.md` (all its constraints still apply)

## Intent and the why

The owner wants Duolingo-style accountability: a calendar to **plan** which
days they train and **see** which days they actually did, a **streak** that
rewards consistency, and **push reminders** on planned days with "clever"
motivation that uses their own data. Still personal, offline, free — no
server, no AI service; messages are composed on the phone from templates.

## Goals

1. **Weekly plan** — for each weekday choose a routine or "rest". Repeats
   every week.
2. **Per-day changes** — move one planned day to another date, or skip it,
   without changing the weekly pattern.
3. **Calendar** — month view marking: trained (✓), planned-but-missed (✗),
   today planned (●), future planned (○) with routine name. Tap a day → that
   day's workout(s), or the planned routine with a Start button (today only).
4. **Streak** — number of planned workouts kept in a row (rules below),
   shown on the calendar ("🔥 Streak: 5 planned workouts in a row").
5. **Reminders on planned days** at **11:00, 15:00 and 18:00** (owner's
   choice), with escalating tone; remaining reminders for a day are cancelled
   once a workout is started that day.
6. **Long-gap nudge** — when 4+ days pass with no workout at all, one
   "we miss you" reminder at 11:00.
7. **Milestone celebration** in-app when finishing a workout makes the streak
   hit a milestone.

## Non-goals

- AI-generated or network-fetched messages; any server.
- Sync with Google Calendar or other calendar apps.
- Streak freezes, leaderboards, social sharing.
- Multiple different routines planned on the same day.

## Anti-goals (failure even if it "works")

- A reminder arriving after the owner already trained that day.
- Reminders arriving late (e.g. 11:40 instead of 11:00) or not at all
  because ColorOS killed the app.
- Messages commenting on the owner's body, weight or appearance, or real
  shaming. Cheekiness targets the streak and the equipment, never the person.
- Reminders between 22:00 and 07:00.
- The same message repeated day after day.

## Constraints

- Same device/platform constraints as the main spec (OPPO Reno15 FS,
  ColorOS 16, Android 16, sideloaded, offline).
- Uses the notification plugin, exact-alarm permission and ColorOS
  background-activity guidance already set up for the rest timer (main plan
  Task 9).

## Approaches considered

| Approach | Trade-off | Outcome |
|---|---|---|
| **A. Pre-schedule exact-alarm notifications for the next 14 days**, composing each message at scheduling time; rebuild the schedule whenever relevant data changes | Simplest, most reliable on ColorOS, reuses existing permission/plugin. Message text is computed ahead — but all inputs (streak, lifts, plan) only change when the app is used, which triggers a rebuild; "days since last workout" is computable for a future date. | **Chosen by owner** |
| B. Background job (WorkManager) that composes the message when due | Always-fresh text, but WorkManager is delayed/throttled on ColorOS → misses exact times. | Ruled out |
| C. Exact alarm that wakes a background Dart isolate to compose then show | Fresh and on time, but needs background engine + DB open in seconds; ColorOS may still block; much more complexity for no real gain. | Not chosen |

## Decided parts of the how

### Planning data

- **Weekly pattern**: weekday (Mon–Sun) → routine id or rest. Default: all
  rest (no reminders until the owner sets a plan).
- **Day overrides**: for a specific date either *skip* (no workout planned)
  or *planned routine X* (used when a day is moved: the source date gets a
  skip override, the target date gets a planned override).
- **Planned days** for any date range = weekly pattern, then overrides
  applied. A routine deleted later turns its planned days into
  "planned: workout" (still a planned day, routine name shown as
  "Workout").

### Streak rules (owner agreed: rest days never break it; one late day is forgiven)

- Only planned days count. Rest days are neutral.
- A planned day is **kept** if a workout was started on that date, or on the
  following date (one-day grace).
- Each workout can keep at most one planned day; a workout keeps its own
  date's planned day first, and only otherwise the previous date's.
- A planned day is **pending** (doesn't break the streak) until its grace
  day has ended. Today and yesterday are therefore never counted as missed
  yet.
- Streak = number of kept planned days counted back from the most recent
  non-pending planned day (plus kept pending days), stopping at the first
  missed planned day.
- Unplanned workouts show ✓ on the calendar but do not add to the streak.
  (My call — keeps the streak meaning "kept your plan".)

### Reminder schedule

- For each planned day in the next 14 days: slots at the owner's times,
  default **11:00 / 15:00 / 18:00**, editable in Settings, plus a master
  on/off toggle.
- Today's slots that are already in the past are not scheduled. If a workout
  has been started today, no slots for today are scheduled.
- **Long-gap nudge**: on the first date where 4 full days have passed with no
  workout, one message at the first slot time (11:00 default), unless that
  date is a planned day (normal reminders cover it). Repeats on day 7 and
  then weekly while the gap continues. (Repeat cadence is my call.)
- No slot may fall between 22:00 and 07:00 — times outside that window are
  rejected in Settings.
- Rebuild the whole schedule (cancel all reminder notifications, schedule
  fresh) on: app start, app returning to foreground, workout start, workout
  finish/discard, weekly plan or override change, reminder settings change,
  backup import, and timezone change. Exact alarms survive reboot via the
  notification plugin's boot handling.
- Reminder notifications use their own channel "Workout reminders" (normal
  notification sound, not the rest-timer alarm channel) and their own ID range
  so they never cancel the rest timer. Tapping one opens the app on the
  Workout tab.

### Message engine (pure Dart, testable)

- Inputs (facts computed at scheduling time for the target date): slot
  (morning / afternoon / evening / gap-nudge), planned routine name, first
  exercise of that routine and its last-session best set, current streak and
  next milestone, whether the streak is at risk on that date (a missed day
  would break it), most recent personal best within the last 7 days, the
  most neglected tracked muscle group and days since it was trained, days
  since the last workout.
- Template pools per slot, each template declaring which facts it needs;
  the engine picks only templates whose facts are present. Tone by slot:
  11:00 friendly plan, 15:00 nudge, 18:00 cheeky last call; the cheeky
  templates are only eligible when the streak is ≥ 3 or at risk, otherwise
  18:00 uses a friendly-firm template. Gap nudges are warm, not guilt-heavy.
- At least **8 templates per slot** and 6 gap-nudge templates at launch,
  written in English with occasional emoji, matching the agreed examples:
  - "Push Day today 💪 Last time: bench 80 kg × 8. One more rep?"
  - "Still on for Push Day? Hamstrings haven't seen you in 9 days."
  - "Your 12-workout streak is looking nervous 👀 There's still time."
- No repeats: the last 10 template ids used are remembered and avoided when
  an alternative exists. Selection is otherwise random.
- Weights in messages use the owner's kg/lb setting.

### Calendar UI

- Lives at the top of the **Workout** tab (the app already has five tabs):
  streak line, month grid with marks, then the existing Resume / Start
  empty / routines / History content below. My call.
- Tapping a day: past day → list of that day's workouts (open detail);
  today → planned routine with Start, or "Start empty workout"; future
  planned day → "Move to…" (date picker) and "Skip"; future rest day →
  "Plan a routine here" (creates a planned override).
- "Edit weekly plan" opens a screen with seven rows (Mon–Sun), each a
  routine dropdown with "Rest".

### Milestones

- Milestones at streak **5, 10, 25, 50, 100**, then every 50. Finishing the
  workout that reaches one shows a celebratory dialog in the app.

## Calls made by me (owner can override)

- Unplanned workouts don't increase the streak.
- Long-gap nudge repeats at day 7, then weekly.
- Calendar placed at the top of the Workout tab.
- Milestone list 5/10/25/50/100/+50.
- Reminder channel uses normal notification sound and respects Do Not
  Disturb.
- Week starts on Monday in the calendar.

## Skips (owner's decision)

- The owner gets **2 free skips every 3 months**. A free skip turns that
  planned day into a neutral day (like rest) — it never breaks the streak.
- Periods are calendar quarters (Jan–Mar, Apr–Jun, Jul–Sep, Oct–Dec); unused
  skips don't carry over. (Quarter boundaries are my call.)
- Skipping when no free skips are left is still allowed, but that day then
  counts as a **missed** planned day (✗, breaks the streak). The Skip dialog
  says which applies: "Use a free skip (1 of 2 left this quarter)" or "No
  free skips left — this will count as missed".
- Moving a planned day to another date never uses a skip.
- A skip is counted in the quarter of the skipped date.

## Settled after builder review (my calls)

- **What counts as "trained" on a date:** a workout whose *local start date*
  is that date and that has at least one completed non-warm-up set. Drives
  ✓ marks and the streak. A workout that is discarded (deleted) no longer
  exists, so it never counts.
- **Reminder suppression:** any workout started today (any routine, or
  empty), finished or still in progress, cancels today's remaining
  reminders. Discarding it triggers a rebuild, which restores today's
  remaining reminders — so starting-then-discarding can't silence reminders
  and keep nothing.
- **Streak is always derived** from workouts + plan, never stored. Editing a
  workout's date or sets in History therefore updates the streak.
- **Plan history:** the weekly pattern is versioned with an
  *effective-from* date. Editing the pattern creates a new version
  effective from today; past dates keep the pattern that applied then, so
  editing the plan never rewrites past ✓/✗ marks or the streak. Dates before
  the first pattern version have no planned days.
- **Moving a day:** source must be today or a future planned day; target
  must be today or later and not already a planned day (the date picker
  disables those).
- **Facts for future reminder dates** are computed "as if no further
  workouts happen before that date". That is exactly what will be true if
  the owner doesn't open the app, and any workout logged means the app was
  opened, which rebuilds the schedule. *Streak at risk* on date D: the
  computed streak is > 0 and some planned day's grace period ends on D, or D
  is planned and its grace ends the next day while the previous planned day
  is still pending.
- **Horizon:** 28 days (≤ 84 slot alarms + gap nudges, well below platform
  limits), so a long absence still gets gap nudges on days 4, 7, 14, 21, 28.
- **Exact alarms:** `USE_EXACT_ALARM` is granted for this sideloaded timer
  app; if `canScheduleExactNotifications` ever reports false, schedule
  inexact and show a warning banner in reminder settings with a "Fix" button
  (same checklist as the rest timer).
- **Times are local wall-clock times.** The device timezone name is stored;
  on app start/resume, if it changed, rebuild.
- **Gap nudge:** the gap counter resets only when a workout is logged; normal
  planned-day reminders still fire during a gap.
- **Message facts:** "tracked" muscle groups = groups whose threshold is not
  off; the most neglected one is the tracked group with the most days since
  last trained (ties → lowest weekly sets). The first exercise's last best
  set is phrased per set type ("80 kg × 8", "12 reps", "+10 kg × 6",
  "60 s"). Milestones after 100 continue every 50 (150, 200, …).
- **Backup:** the weekly pattern versions, day overrides and reminder
  settings (including recent template ids) are included in the backup like
  every other table.

## Left to the builder

- Table layout for pattern and overrides; how planned days are computed
  efficiently for a month.
- Exact template wording beyond the examples (within the tone rules).
- Calendar widget implementation (custom grid vs. a package).
- How "app returning to foreground" is detected.

## Placement in the build plan

Two new tasks inserted after Task 15 (Backup) and before the final release
task: (1) calendar, plan & streak; (2) reminder engine & scheduling. They
depend on Tasks 8–11 (workouts, notifications/permissions, Workout tab,
best-set detection).

# Device acceptance checklist (OPPO)

Install the release APK first (see README). Turn airplane mode on for the main walk-through.

## Install and update
- [ ] Install the APK; it opens and the exercise library shows a drawing on every card, offline.
- [ ] Log a workout and a measurement, bump `version` in `pubspec.yaml`, rebuild, install over the old app (no uninstall); both entries are still there.

## Core walk-through (airplane mode on)
- [ ] Browse the library and filter by home equipment; only matching exercises show.
- [ ] Build a "Push Day" routine; volume warnings appear when a muscle is under/over target.
- [ ] Run Push Day, lock the screen during rest; the rest alarm sounds on time.
- [ ] Start a set timer, swipe the app away; the rest alarm still sounds.
- [ ] Log a warm-up set and a timed plank; both save and the plank shows a duration.
- [ ] Start a routine with 2 planks and do not touch the phone: "Get ready" counts down, the phone buzzes at the start and end of each hold, and both sets are saved with a rest between them.
- [ ] Start a timed set and turn the screen off: the notification counts down, "Time is up" arrives on time, and after unlocking the set is saved.
- [ ] Open muscle balance; the logged sets appear in the right muscle groups.
- [ ] Log body measurements; the chart shows the new points.
- [ ] Take front, side and back progress photos, then compare two dates; both photos show side by side.
- [ ] Switch units to lb and back to kg; all weights convert and nothing is lost.

## Photos and privacy
- [ ] Open the OPPO Photos/Gallery app; the progress photos are NOT visible there.
- [ ] Add a progress photo from the gallery; the original stays in the gallery and no leftover copy appears in the camera/cache folder.

## Crash recovery
- [ ] Force-stop the app mid-workout, reopen it; a resume dialog appears and all logged sets are intact.

## Backup
- [ ] Export a backup via the share sheet and choose Save to Files; the file is saved.
- [ ] Wipe app data (or uninstall/reinstall), import the backup; workouts, routines, measurements and photos all return.

## Calendar and reminders
- [ ] Set a weekly plan with today planned; today shows as planned in the calendar.
- [ ] Set reminder times a few minutes ahead, lock the phone and swipe the app away; the reminder arrives on time with a sensible message.
- [ ] Tap a reminder while the app is open; the Workout tab opens.
- [ ] Tap a reminder after swiping the app away; the app launches on the Workout tab.
- [ ] Start a workout; later reminders for today do not arrive.
- [ ] Discard that workout; today's remaining reminders come back.
- [ ] Skip a future planned day; the free-skip counter drops by one.
- [ ] Set a reminder for after a phone restart, restart the phone; the reminder still arrives.
- [ ] Restore reminder times to 11:00 / 15:00 / 18:00.

## Controller and screen
- [ ] Pair the 8BitDo Micro (Android / D-input mode). On the workout screen press A; a set is logged with the pre-filled values and the rest timer starts.
- [ ] Press B during rest; 30 s is added. Pressing A twice quickly logs only one set.
- [ ] The screen stays on for the whole workout and may sleep again after leaving the workout screen.
- [ ] Switch the controller to keyboard mode; in Settings > Controller buttons re-learn Complete set by tapping it and pressing the button; it works on the workout screen.
- [ ] Map Undo last set; one press only prompts, a second press within 3 s removes the last set and resets the rest timer.

## Exercise library
- [ ] On an exercise detail screen tap Search on YouTube; the YouTube app opens with results for that exercise name.

## Rest lock and workout screen
- [ ] After Done the weight/reps fields are greyed and Done is hidden until the rest ends (alarm buzzes) or you tap Skip; then they are editable again with the pre-filled values.
- [ ] Force-stop the app mid-rest and reopen it, then Resume: the rest countdown and lock continue from the right time; if the rest ended while the app was closed the fields are unlocked and no alarm rings.
- [ ] The header shows a workout clock (⏱ mm:ss) that keeps counting after resuming the workout.
- [ ] The How-to card is open on set 1 of each exercise and collapsed afterwards; Search on YouTube from it opens YouTube.
- [ ] Log a set, switch to YouTube and pull down the shade: the "Rest" notification shows a large timer (about 30sp collapsed, bigger when expanded) counting down by itself, with "Rest · Next: <exercise> · set N of M" under it, and the same full content shows on the lock screen (needs Settings -> Notifications -> Lock screen -> show content). +30 s in the app moves it, Pause turns the timer into static "m:ss paused", Skip/rest end turns it into a static "GO · Set N of M" (just "GO" for an ad-hoc exercise) with the exercise name under it, no workout clock.
- [ ] Tapping the workout notification opens the app where you left off (Workout tab after a cold start); Finish or Discard removes it. Force-stopping mid-workout leaves no stale notification.
- [ ] Rest end with the phone unlocked (app open or in the background, e.g. YouTube): strong vibration plus a short (under 3 s) alarm sound; with the screen locked: only the notification buzz, no extra in-app sound. An alarm-clock icon shows in the status bar during a rest.
- [ ] "Rest over" arrives on time (screen off, app in background, several minutes of rest). Starting the next rest after leaving "Rest over" unswiped makes a fresh "Rest over" pop up again; an untouched one disappears by itself after about 2 minutes.
- [ ] Known limitation: tapping the alarm-clock icon or the "next alarm" chip during a rest shows "Rest over" early; just do not tap it.

## Automatic backup
- [ ] Settings > Automatic backup: turn it on and choose a Google Drive / OneDrive synced folder; open the app again after a few seconds and a record-to-fit-auto-YYYY-MM-DD.zip file appears in that folder and Settings shows Last backup: today.
- [ ] Revoke the folder (remove it or its access in system settings) and reopen the app after 7 days (or clear Last backup); a failure banner with Fix shows in Settings, plus a snackbar on the next app open; Fix re-picks the folder and clears it.

## Time-based cardio
- [ ] Open a cardio exercise (e.g. Rowing Machine): the set entry shows Min and Sec fields with -30 s / +30 s buttons; entering 10 min 0 sec logs "10:00", sec 75 disables Done; adding it to a routine defaults to 1 set x 10:00 with 1:00 rest.

## Routine colours
- [ ] Each routine has a colour dot in Routines and in the workout "Now / Next" strip; the editor's swatch row changes it. In the calendar, trained days are filled circles in the routine colour with a white tick, missed days are outlined with a red cross, planned days are outlined (today with a dot), an empty workout is grey, and the legend under the month lists only the routines in that month. Colours stay readable in both light and dark themes.

## Fitness profile
- [ ] Progress > Fitness profile shows a five-axis radar (strength, endurance, cardio, flexibility, body fat) with a faint outline for one month ago; it stays readable in light and dark themes and the axis names are not clipped. After a few weeks of history each axis shows a level (50 = same as 3 months ago); tapping an axis explains what counts. An axis not trained for over 2 weeks shows an hourglass with the days and fades 5 points a week; without a body profile the Body fat axis offers Set up body profile.

## Library grid
- [ ] Library and the routine picker show a 2-column card grid that scrolls smoothly through all 876 exercises; the top-bar toggle switches to list and the choice survives a restart. The icon strip (heart, one body icon per muscle group, Cardio, Stretching) scrolls sideways, highlights selected icons and filters; hearts persist across restarts and the heart filter shows only favourites. Each card shows a drawing; a custom exercise shows its own photo, the drawing for its name (try "Dead Hang"), or front and back figures with the main muscles in full colour and assisting ones paler.

## Finish
- [ ] Everything above passes; tag the release `v1.0.0`.
- [ ] Active workout: order is entry/Done, then How-to, then "Sets done" at the bottom; tapping a logged set during rest opens the edit dialog (edit, warm-up toggle, delete) on a real device.

## Rest-end sound setting
- [ ] Settings > "Sound at rest end" is off by default; with it off, a rest ending vibrates (in-app and via the notification) and plays no sound.
- [ ] Turn it on with headphones connected; the rest-end sound plays through the headphones only, not the phone speaker. Without headphones it plays on the speaker.
- [ ] After updating from an older build, the old "Rest timer" notification channel is gone and the new "Rest timer" channel appears in system settings.
- [ ] System navigation insets: on an edge-to-edge phone (gesture bar and 3-button nav) scroll every screen, list and sheet to the end; last row/button is fully visible above the bar.

## Workout lock
- [ ] Settings > "Lock phone to app during workouts" is off by default; turning it on the first time shows the setup sheet, and its "Open settings" button opens the system security settings where App pinning lives (check on ColorOS). Turn on App pinning and "Require password to unpin" there.
- [ ] With the setting on, starting a workout pins the app (the system "Pin app?" prompt appears each time the app asks to pin, including the re-pin after YouTube; confirming slowly must not show the setup sheet); Home and Recents do nothing and back does nothing on the workout screen. If App pinning is off in system settings, the setup sheet appears instead.
- [ ] The lock button in the top bar unlocks with fingerprint/face, falling back to the phone PIN; a wrong or cancelled prompt keeps it locked. After unlocking, other apps can be used, the workout and rest timer keep running, and returning to the app does not lock again; the button locks again on demand.
- [ ] While locked, "Search on YouTube" asks for fingerprint, opens YouTube, and the app is pinned again when you come back to it.
- [ ] While locked, Finish and Discard workout ask for fingerprint first; after finishing, the phone is no longer pinned.
- [ ] Cold start and workout start show no odd status-bar colour or flash during the splash after the AppCompat theme change, in light and dark mode.
- [ ] On a phone with no screen lock set, Finish and Discard do not get stuck on an auth prompt (the lock is then unprotected; the setup sheet says a screen lock is needed).
- [ ] Settings > Appearance: Light, Dark and Black switch the theme immediately; Black shows pure black backgrounds on every screen (no grey panels or unreadable text). System default follows the phone's dark mode.
- [ ] Choosing an accent recolours buttons, tabs and highlights live, while routine colours, calendar trained ticks, missed/error red and PR gold stay the same. "Wallpaper colours" on Android 12+ takes colours from the wallpaper (and follows a wallpaper change); on older Android it falls back to the chosen accent.
- [ ] Exercise detail chart: metric chips and 3M/6M/Year/All range read well on a narrow phone; gold PR dots are visible in light, dark and Black themes; tapping a point shows its date and value.
- [ ] Plate calculator: on a barbell and an e-z curl bar exercise the line under the weight field reads "per side: ..." and fits on a narrow phone with the emoji rendering; Settings > Plate calculator edits (bar weights, plate pairs, add/remove sizes) persist and switching kg/lb shows that unit's own defaults.
- Learned estimate: after finishing a workout started from a routine, the routine's estimate shows "· based on your last N workouts"; a routine with none shows "· based on your other workouts".

## Auto-move missed workouts
- [ ] Miss a planned workout (don't train that day or the next), open the app two days later: a SnackBar "<Routine> moved to <day> (missed <day>)" appears, the calendar shows the old day as moved (no streak break) and the target day as planned, and reminders follow the new day. Several misses show "N missed workouts moved — see calendar". Settings > "Move missed workouts to the next free day" off stops it; a routine's "Move to the next free day if missed" switch off leaves that routine's miss as a normal miss.

## Hold to finish
- [ ] In a workout, a quick tap on the top-bar Finish only shows "Hold Finish to end the workout" and the workout continues; pressing and holding fills the button left to right for under a second, buzzes, and finishes. Letting go halfway rolls the fill back and does nothing. The "All sets done — finish workout" button at the end of the list still finishes on a tap.

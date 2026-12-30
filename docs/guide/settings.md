# Settings

[Guide](README.md) › Settings

Every setting, in the order it appears in the app. Changes save straight away.

| Section | Settings |
|---|---|
| [Appearance](#appearance) | Light or dark, accent, wallpaper colours |
| [Weight unit](#weight-unit) | kg or lb |
| [Muscle targets](#muscle-targets) | Sets per week for each muscle group |
| [Rest timer](#rest-timer) | Permissions, sound, missed workouts, RPE |
| [Controller](#controller) | Gamepad buttons |
| [Body profile](#body-profile) | Sex, height, body fat measurements |
| [Routine estimate](#routine-estimate) | Time per set |
| [Plate calculator](#plate-calculator) | Bars and plates you own |
| [Progression](#progression) | Hints and weight step |
| [Reminders](#reminders) | On or off, three times |
| [Backup](#backup) | Automatic backup, export, import |
| [Claude](#claude) | Instructions, import, export |
| [Webhook](#webhook) | Send finished workouts to an address |
| [Workout lock](#workout-lock) | Keep the phone on the workout |
| [About](#about) | Privacy policy |

<p>
  <img src="../images/screen-settings.png" width="24%" alt="Appearance settings: mode, accent colours and wallpaper colours">
  <img src="../images/screen-settings-targets.png" width="24%" alt="Weight unit and the weekly sets target for each muscle group">
  <img src="../images/screen-settings-rest.png" width="24%" alt="Rest timer, controller, body profile and routine estimate settings">
  <img src="../images/screen-settings-plates.png" width="24%" alt="Plate calculator with bar weights and pairs of each plate">
</p>

## Appearance

| Setting | Default | What it does |
|---|---|---|
| **Mode** | System default | **System default** follows the phone. **Light** and **Dark** are fixed. **Black** is a dark mode with a pure black background, which saves power on OLED screens |
| **Accent** | Teal | The colour of buttons and highlights: teal, blue, indigo, purple, pink, red, orange or green |
| **Wallpaper colours** | Off | Takes the colours from your wallpaper instead of the accent. Needs Android 12 or newer |

## Weight unit

**Default: kg.** Choose **kg** or **lb**. Your history is converted for display,
so you can switch at any time without losing anything.

Each unit has its own plate calculator settings. Body measurements such as waist
stay in centimetres.

## Muscle targets

**Default: 10 sets per week** for every group except forearms, hips and neck,
which are **Off**.

Tap a group to enter 1 to 50 sets, or turn on **Off** to stop checking it.
**Reset to defaults** restores all groups.

The targets decide the ✓, ⚠ low and ⚠ missing marks in the
[routine editor](routines.md#muscles-per-week) and in
[Muscle balance](progress.md#muscle-balance). Reminders also use them: a group that
is **Off** is never mentioned as one you haven't trained for a while.

## Rest timer

| Setting | Default | What it does |
|---|---|---|
| **Rest timer permissions** | – | Opens the [permission checklist](getting-started.md#permissions). Look here first if alarms are late |
| **Sound at rest end** | Off | Plays a sound when a rest is over and when a [timed set](workouts.md#timed-sets) starts and ends, through your headphones if connected. The phone always vibrates |
| **Move missed workouts to the next free day** | On | See [Missed workouts](planning.md#missed-workouts). You can also turn this off for a single routine |
| **Track RPE** | On | Shows the effort scale when you log a set. Turning it off hides the scale; ratings you already logged are kept |

How long you rest is set for each exercise in its
[routine](routines.md#editing-an-exercise).

## Controller

<img src="../images/screen-controller.png" width="260" align="right" alt="Controller buttons: Complete set on A, Add 30 s rest on B, the others not set">

**Controller buttons** links the buttons of a gamepad to actions in a workout.
Tap an action, then press the button you want. **×** clears it. A button can do
only one thing, so giving it a new action removes the old one.

| Action | Default |
|---|---|
| Complete set | A |
| Add 30 s rest | B |
| Skip rest | Not set |
| Pause / resume rest | Not set |
| Undo last set | Not set |

<br clear="both">

## Body profile

<img src="../images/screen-body-profile.png" width="260" align="right" alt="Body profile with sex, height and which measurement is waist, hips, neck and body fat">

Used only for the [body fat estimate](progress.md#body-fat) and the fitness
profile.

| Field | Notes |
|---|---|
| **Sex** | The formula differs for men and women |
| **Height** | 100 to 250 cm |
| **Which measurement is which** | Tells the app which of your measurements are waist, hips, neck and body fat %. Already filled in, so change it only if you track them under other names |

Tap **Save** to keep the changes.

<br clear="both">

## Routine estimate

**Time per set. Default: 30 seconds.** How long one set of reps takes you, from 5
to 300 seconds. The app uses it to
[estimate how long a routine takes](routines.md#how-the-time-estimate-works).
Timed sets use their own length.

## Plate calculator

Used for the "per side" line when you log a barbell or EZ bar exercise.

| Setting | Default in kg | Default in lb |
|---|---|---|
| **Bar weight** | 20 | 45 |
| **EZ bar weight** | 10 | 25 |
| **Plates**, 4 pairs of each | 25, 20, 15, 10, 5, 2.5, 1.25 | 45, 35, 25, 10, 5, 2.5 |

- **−** and **+** set how many **pairs** you have, up to 10. The bin removes a
  size.
- **Add plate size** adds one from 0.25 upwards. You can have up to 10 sizes.
- **Reset to defaults** restores the table above.

Set this to match your gym, so the line shows plates you really have. It does not
change the suggested weight.

## Progression

| Setting | Default | What it does |
|---|---|---|
| **Progression hints** | On | Suggests a small step up after you reach your target. See [What gets filled in](workouts.md#what-gets-filled-in) |
| **Weight step** | 2.5 kg or 5 lb | The size of that step, up to 20 kg. Choose what your plates allow, for example 1 kg if you have 0.5 kg plates |

## Reminders

| Setting | Default | What it does |
|---|---|---|
| **Workout reminders** | On | Reminds you on planned days, and after several days without training. See [Reminders](planning.md#reminders) |
| **Morning** | 11:00 | First reminder |
| **Afternoon** | 15:00 | Second reminder |
| **Evening** | 18:00 | Last reminder |

Times must be in order and between 07:00 and 22:00. If notifications or exact
alarms are not allowed, a warning with a **Fix** button appears here.

## Backup

| Setting | Default | What it does |
|---|---|---|
| **Automatic backup** | Off | Saves a zip once a week to a folder you choose |
| **Choose folder** | – | The folder for automatic backups, and when the last one was made |
| **Export backup** | – | Creates a backup now and lets you share or save it |
| **Import backup** | – | Restores a backup. **Replaces everything in the app** |

Details: [Backup](data.md#backup).

## Claude

| Setting | What it does |
|---|---|
| **Copy instructions for Claude** | Copies the routine format and your exercise and routine names, to paste into Claude |
| **Import routines from Claude** | Reads a file or the clipboard and shows a preview first |
| **Export for AI analysis** | Shares your training as a text file, without photos |

Details: [Claude](data.md#claude).

## Webhook

| Setting | Default | What it does |
|---|---|---|
| **Send finished workouts** | Off | Sends each finished workout to the address below |
| **Address** | Not set | An `https://` or `http://` address, and an optional secret |
| **Send test** | – | Sends a test message and shows the reply |

After the first delivery you also see when it happened, the last reply or error,
and how many workouts are waiting.

Details: [Webhook](data.md#webhook) and the [webhook guide](../webhook.md).

## Workout lock

**Lock phone to app during workouts. Default: off.** Pins the phone to the app
whenever a workout starts. Unlocking needs your fingerprint, face or PIN. The
first time you turn it on, the app explains how to set up Android's app pinning.

Details: [Locking the phone to the app](workouts.md#locking-the-phone-to-the-app).

## About

**Privacy policy** opens the [policy](../privacy-policy.md): what the app stores
and when data leaves your phone.

**Exercise drawings** names the people who made the drawings and their licence.

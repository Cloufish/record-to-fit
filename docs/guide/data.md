# Backup, Claude and webhook

[Guide](README.md) › Backup, Claude and webhook

Your data is stored only on your phone. If you lose the phone without a backup,
the data is gone. This page covers the ways to copy it or send it somewhere, all
found in **Settings**.

- [Backup](#backup)
- [Moving to a new phone](#moving-to-a-new-phone)
- [Claude](#claude)
- [Webhook](#webhook)

<p>
  <img src="../images/screen-settings-backup.png" width="32%" alt="Settings for progression, reminders and backup">
  <img src="../images/screen-settings-claude.png" width="32%" alt="Settings for Claude and the webhook">
  <img src="../images/screen-import.png" width="32%" alt="Import preview: Push day will be replaced, Hanging core is new">
</p>

## Backup

A backup is a zip file with everything: workouts, routines, measurements, photos
and settings. It is **not encrypted**, so keep it somewhere private.

### Automatic

Turn on **Automatic backup** and choose a folder. A folder that Google Drive or
OneDrive syncs also protects you if the phone is lost.

- The app saves a backup once a week, when you open it or finish a workout.
- It keeps the newest 5 and removes older automatic ones. It never touches other
  files in the folder.
- If a backup fails, for example because the folder is gone, a message appears
  when you open the app. In Settings, tap **Fix** and choose the folder again.

### By hand

**Export backup** creates the same zip and opens the share menu, so you can save
it to Drive, send it to a computer, or keep it in Files.

### Restoring

**Import backup** shows what the file contains and asks before doing anything.

> [!WARNING]
> Restoring **replaces everything** in the app. If you have workouts you want to
> keep, export a backup of them first.

You can't restore while a workout is running.

## Moving to a new phone

1. On the old phone, tap **Settings → Export backup** and save the zip where the
   new phone can reach it, such as Google Drive.
2. [Install the app](getting-started.md#install) on the new phone.
3. Tap **Settings → Import backup** and choose the zip.
4. If you used automatic backup, choose its folder again.
5. Start a workout and go through the
   [permissions](getting-started.md#permissions).

## Claude

[Claude](https://claude.ai) is an AI assistant. The app works with it through
files and the clipboard. It does not connect to your Claude account, and it
sends nothing by itself.

### Getting routines from Claude

1. In the app, tap **Copy instructions for Claude**. This copies the file format,
   your exercise names and your routine names.
2. Paste them into a chat, or into the instructions of a Claude project so you
   only do it once.
3. Ask for what you want, for example "Write me a three-day plan for home with
   a pull-up bar and one kettlebell".
4. Copy Claude's reply, or save it as a file.
5. In the app, tap **Import routines from Claude** and choose **Paste from
   clipboard** or **Choose file**.

You see a preview before anything changes:

- A routine with the **same name** as one of yours replaces it. Your history, plan
  and links to it are kept. Turn the switch off to keep both.
- Exercises the app doesn't know are created and listed under **New exercises**.
- Notes from Claude are added to exercises that don't have one yet. Yours are
  never overwritten.
- If something in the file is wrong, the preview says what, and nothing is
  imported.

See an [example file](../examples/claude-routines-home-gym.yaml).

### Export for AI analysis

**Export for AI analysis** creates a text file with your workouts, workout and
exercise notes, routines, weekly plan and measurements. Photos are not included.
Give it to Claude or another assistant with a question such as "Which lifts have
stalled since October?".

What you share is then covered by that service's privacy policy.

## Webhook

The app can send every finished workout to a web address, for example to start a
workflow in [n8n](https://n8n.io). It can show a short reply, such as "3rd workout
this week". It is off by default.

1. Turn on **Send finished workouts** and enter the address. A secret is
   optional.
2. Tap **Send test** to check it.

A workout is sent when you close its summary. Without a connection it waits and
goes out later; **Send waiting workouts now** tries again at once.

Use an `https://` address. With `http://` the data travels unencrypted.

The [webhook guide](../webhook.md) has the n8n steps, the data format and how to
reply.

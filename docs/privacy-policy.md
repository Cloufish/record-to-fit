# Privacy policy for Record to Fit

Effective 29 December 2026

This policy covers the Android app Record to Fit (`dev.recordtofit.app`),
developed by Cloufish.

**In short:** Record to Fit has no account, no ads, no analytics and no server.
What you enter stays on your phone unless you choose to send it somewhere. The
developer never receives it.

## What the app stores on your phone

- Workouts, routines, plans, records and notes
- Body measurements you enter, such as weight, body fat, height and sex
- Progress photos, and photos you add to your own exercises
- App settings, including a webhook address and secret if you set one

Some of this is health and fitness information. The app uses it only to show
your training log, charts, suggestions and reminders. It is kept in the app's
private storage, which other apps cannot read. Progress photos do not appear in
your gallery.

## When data leaves your phone

This happens only in the cases below. Apart from Android backup, each one is
something you start or turn on yourself.

- **Backup export.** The app creates a zip with all your data, photos and
  settings, and you choose where to send it. The zip is not encrypted, so keep
  it somewhere private.
- **Automatic backup.** If you turn this on, the app saves the same zip to a
  folder you pick. If another app syncs that folder to the cloud, that service
  receives the file.
- **Export for AI analysis.** The app creates a text file with your workouts,
  notes, routines and body measurements, without photos. You choose which app
  or service gets it. **Copy instructions for Claude** puts your exercise and routine
  names on the clipboard.
- **Webhook.** If you turn this on, the app sends each finished workout and its
  note to the web address you entered, with your secret if you set one. The app
  accepts addresses starting with `http://`, which are not encrypted in
  transit. Use `https://` to protect the data on its way.
- **Search on YouTube.** Tapping this opens YouTube or your browser with the
  exercise name as the search.
- **Android backup.** If backup is turned on in your phone's settings, Android
  may include the app's data in the backup in your Google account. You can turn
  this off in the phone's settings.

Once data reaches another app or service, that service's own privacy policy
applies. The developer does not sell your data or share it with anyone.

If you install the app from Google Play, Google may give the developer install
numbers and crash statistics that do not identify you. They do not contain what
you enter in the app.

## Permissions

| Permission | Why the app asks |
|---|---|
| Notifications | Shows the rest timer, the rest alarm and workout reminders |
| Alarms and reminders | Rings the rest alarm on time |
| Run in the background, start after a restart | Keeps the timer running and restores reminders |
| Vibration | Signals the end of a rest |
| Fingerprint or screen lock | Unlocks the optional workout lock. Android does the check, and the app only learns whether it succeeded |
| Internet | Sends the webhook, if you turn it on |

To add a photo, you take one with your camera app or pick one yourself. The app
does not have access to the rest of your gallery.

## Keeping and deleting data

Your data stays on the phone until you delete it. You can delete workouts, sets
and photos in the app. To delete everything, uninstall the app or clear its
storage in Android's settings.

Files you exported, data sent to a webhook and Android backups are not removed
with the app. Delete those where they are stored. The developer holds no copy
of your data, so there is nothing to request or delete on the developer's side.

## Children

The app is not directed at children under 13.

## Changes

Changes to this policy are published on this page with a new date. Earlier
versions are in the
[page history](https://github.com/Cloufish/record-to-fit/commits/main/docs/privacy-policy.md).

## Contact

For privacy questions, open an issue at
[github.com/Cloufish/record-to-fit/issues](https://github.com/Cloufish/record-to-fit/issues).
Issues are public, so do not include personal or health information.

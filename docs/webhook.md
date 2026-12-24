# Workout webhook (n8n)

Record to Fit can POST every finished workout as JSON to a URL you choose,
for example an n8n **Webhook** node.

## Set it up

1. In n8n, add a **Webhook** node: method `POST`, and copy its production URL.
2. In the app: **Settings → Webhook → Send finished workouts**, paste the URL.
   Optionally set a secret; it is sent in the `X-Webhook-Secret` header, so
   n8n's *Header Auth* credential can check it.
3. Tap **Send test**. n8n receives `{"event": "test", ...}`.

The workout is sent when you close the summary after **Finish**, so the note
you type there is included. If the phone is offline or the server fails, the
workout waits in a queue (up to 20) and goes out the next time the app starts
or a workout is finished. **Send waiting workouts now** retries by hand.

## Replying to the app

The app shows a short reply from the receiver after the workout is sent.
In n8n, set the Webhook node to respond with **Respond to Webhook** and
return either:

- JSON with a `reply` (or `message`) field: `{"reply": "3rd workout this week"}`
- or plain text (`Content-Type: text/plain`).

n8n's automatic `Workflow was started` answer is ignored. Replies are cut to
300 characters.

## Payload

```json
{
  "event": "workout.finished",
  "source": "record-to-fit",
  "sentAt": "2026-12-24T19:02:11.000",
  "workout": {
    "id": 412,
    "title": "Push day",
    "routine": "Push day",
    "startedAt": "2026-12-24T18:00:00.000",
    "finishedAt": "2026-12-24T18:52:00.000",
    "durationMinutes": 52,
    "workingSets": 9,
    "volumeKg": 3263,
    "volumeChangeKg": 120,
    "note": "Felt strong, left shoulder a bit tight.",
    "records": [
      {"exercise": "Bench Press", "title": "Heaviest weight", "value": "62.5 kg × 5"}
    ],
    "exercises": [
      {
        "id": "bench",
        "name": "Bench Press",
        "sets": [
          {"type": "weightReps", "weightKg": 62.5, "reps": 5, "seconds": null,
           "rpe": 8.0, "warmup": false, "completedAt": "2026-12-24T18:04:00.000"}
        ]
      }
    ]
  }
}
```

Weights are always in kilograms; `volumeChangeKg` is against the previous
workout of the same routine (null without one). Times are local, without a
zone.

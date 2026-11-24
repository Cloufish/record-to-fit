# Automatic backups & progression hints (small changes)

Date: 2026-11-24 · Status: approved by owner (2026-11-24)

## A. Automatic backups

**Intent:** a lost/broken phone must not lose months of data; backups should happen without the owner remembering.

**Goals:**
- Settings → Backup → "Automatic backup": on/off + "Choose folder" (Android Storage Access Framework folder picker; persisted URI permission). Owner is advised to pick a synced folder (Google Drive / OneDrive).
- Trigger: on app start/resume and after finishing a workout, if enabled and the last successful automatic backup is ≥ 7 days old (or none yet).
- File: same format as manual export, named `record-to-fit-auto-YYYY-MM-DD.zip`; keep the newest 5 auto files in the folder, delete older auto files (never touch other files).
- Settings shows "Last backup: N days ago" (or "Never"); on failure (folder gone, permission revoked, write error) store the error and show a banner with "Fix" (re-pick folder) in Settings and a one-time snackbar on the next app open. Never silent.
- Streaming: export and import no longer hold the whole archive in memory (stream files into/out of the zip), so large photo libraries can't run out of memory.

**Non-goals:** background timers/WorkManager (unreliable on ColorOS); cloud APIs; encryption.
**Anti-goals:** an auto backup blocking or slowing the UI noticeably; deleting non-auto files; a failing backup going unnoticed.

**Approach:** run-on-use trigger (chosen) vs. background scheduler (ruled out: ColorOS kills it). SAF folder access via a maintained plugin (builder picks; must support create/list/delete documents in a tree URI). Auto backup runs off the UI's critical path (after first frame / after finish), one at a time.

## B. Progression hints

**Intent:** take the guesswork out of when to add weight — the next session pre-fills a small step up when the last one hit the routine target.

**Goals:**
- Applies only when the exercise is in the active workout's routine with a target (reps, or seconds for timed).
- Condition: in the last finished session of that exercise, every working set reached the target (reps ≥ targetReps, seconds ≥ targetSeconds) and the number of working sets ≥ the routine's targetSets.
- Step (default, editable in Settings → "Progression"): weightReps **+2.5 kg** (or **+5 lb** when unit is lb, stored as kg); bodyweightReps **+1 rep**; timed **+5 s**; assisted **−2.5 kg** assistance (floor 0).
- Pre-fill applies the step to the last session's value for every set of the exercise; the screen shows "↑ +2.5 kg — you hit 3 × 10 last time" (type-appropriate wording).
- If any target was missed: no hint, normal pre-fill (last time's values). No automatic decrease.
- Settings: "Progression hints" on/off (default on), weight step (kg or lb per unit setting), validated > 0 and ≤ 20 kg.
- Controller "Complete set" logs the suggested value (it uses whatever the screen pre-fills).

**Non-goals:** deloads, periodisation, per-exercise increments.
**Anti-goals:** a hint when the routine has no target; changing stored history.

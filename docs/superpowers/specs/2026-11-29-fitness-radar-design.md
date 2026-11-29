# Fitness components radar

Date: 2026-11-29 · Status: approved by owner (2026-11-29)

## Intent and the why
Show, at a glance, how the owner's fitness is developing across five components — measured **only against their own past** ("stronger than I was 3 months ago") — and nudge them to keep every component trained: levels fade after 2 weeks without training a component.

## Goals
1. A **radar (spider) chart** with five axes: **Muscular Strength, Muscular Endurance, Cardiovascular Endurance, Flexibility, Body Fat Composition**. Each axis is a **level 0–100**; **50 = same as 3 months ago**, higher = improved, lower = declined.
2. A faint second outline shows the levels **one month ago** for comparison.
3. **Decay:** for the four trained components, if no qualifying activity in the last **14 days**, the level drops by **5 points per week** of inactivity beyond day 14 (linear, prorated by day, floor 0), until trained again; the axis shows "⏳ N days".
4. **Body fat composition** from tape measurements (US Navy formula); no inactivity decay — instead, if the latest estimate is **> 14 days old**, the axis is greyed with "⏳ measure again".
5. Lives in **Progress → Fitness profile** (new tile), with a short explanation per axis (tap an axis → "what counts" + current vs 3 months ago numbers).

## Non-goals
Comparing with population norms; storing daily snapshots; sharing; editing levels manually.

## Anti-goals
Levels that jump wildly from one session (must be smoothed over weeks); a new user seeing scary zeros (axes without enough history show "Not enough data yet" instead of a number).

## How each level is computed (my calls; the builder may tune constants within these rules)
Common: `metric_now` = value over the **last 28 days**; `metric_base` = value over the 28 days ending **90 days ago** (days −118…−90). Level = clamp(50 + 50 × (metric_now − metric_base) / max(metric_base, ε) , 0, 100) — i.e. +100 % improvement → 100, −100 % → 0. Requires data in both windows, otherwise "Not enough data yet". Decay (goal 3) is applied after.
- **Muscular Strength:** per weighted (weightReps) exercise, best estimated 1RM (Epley, existing `estimatedOneRepMax`) in each window; the metric is the **average relative change** over exercises present in both windows (so adding a new exercise doesn't distort). Qualifying activity for decay: any weightReps working set with ≤ 8 reps.
- **Muscular Endurance:** per exercise, best of: reps in a single working set with ≥ 12 reps (weightReps at same or higher weight counts), bodyweight-rep sets, and longest timed hold for non-cardio, non-stretching timed exercises; average relative change across exercises present in both windows. Qualifying activity: any working set with ≥ 12 reps, any bodyweightReps set, or a non-cardio timed hold.
- **Cardiovascular Endurance:** total **cardio minutes per week** (timed sets of category cardio) in each window. Qualifying activity: any cardio set.
- **Flexibility:** total **stretching / cool-down minutes per week** (timed sets of category stretching, or exercises tagged cooldown) in each window; untimed stretch sets count as 30 s per set. Qualifying activity: any such set.
- **Body Fat Composition:** latest estimated body fat % within each window (now: most recent in the last 28 days; base: most recent in days −118…−90). Level uses the **inverse** change (lower body fat → higher level): 50 + 50 × (base − now)/base, clamped.

## Body fat estimate
- Settings → **Body profile**: sex (male / female) and height (cm; shown in ft/in only if the owner later asks — out of scope now).
- New default measurement type **Neck (cm)** (added for existing installs via a one-time, idempotent migration; never duplicates).
- Estimated body fat % is computed for each date where waist + neck (and hips for female) were all logged on the same day:
  - male: `86.010·log10(waist − neck) − 70.041·log10(height) + 36.76` (inches)
  - female: `163.205·log10(waist + hip − neck) − 97.684·log10(height) − 78.387` (inches)
  - inputs converted from cm; result clamped to 2–60 %; invalid inputs (waist ≤ neck) → no estimate.
- Shown in Progress → Measurements as a derived chart "Body fat (est.)"; not editable; included in backup implicitly (derived from stored measurements + profile settings).

## Settled after builder review (my calls)
1. **Lapsed components.** Each trained axis has an *anchor* date = today if a qualifying set happened in the last 14 days, otherwise the date of the last qualifying set. The raw level is computed with both windows anchored there (now = 28 days ending at the anchor, base = 28 days ending anchor − 90 days). Decay = 5 points × (days since anchor − 14)/7, only when that is positive; floor 0. So a lapsed axis keeps its last real level and keeps fading; it never snaps back to 50 or to "Not enough data". No qualifying set ever → "Not enough data yet".
2. **"One month ago" outline** = the same function evaluated with `asOf = today − 30` (windows shifted, decay as of that date). An axis lacking the history for that date is simply omitted from the outline.
3. **Muscular endurance metric (per exercise, best single set per window):**
   - weightReps: the most reps in one working set with **≥ 12 reps at a weight ≥ the heaviest weight used in such sets in the base window** (prevents "lighter weight, more reps" from counting as improvement); weighted sets under 12 reps never count here.
   - bodyweightReps: most reps in one working set (any count).
   - timed, excluding cardio and stretching/cool-down: longest hold.
   - An exercise counts only if it has a qualifying set in both windows; the axis metric is the unweighted average of per-exercise relative changes.
4. **Overlap is fine:** one set may feed several axes (e.g. a 12-rep heavy set feeds Strength and Endurance).
5. **Flexibility:** exercises with category stretching **or** tagged cool-down; timed sets use their seconds, rep sets count as 30 s each; warm-up-flagged sets count (stretching as a warm-up is legitimate).
6. **Cardio:** exercises with category cardio (library or custom); seconds of timed sets; any cardio set (even without seconds) counts as qualifying activity for decay but adds 0 minutes. Warm-up sets count.
7. **Strength:** weightReps working sets only (assisted, bodyweight and timed excluded); unweighted average of per-exercise relative e1RM change.
8. **General:** in-progress workouts count; dates use the set's completedAt (moved workouts already move their sets); a base value of 0 means "Not enough data yet" for that axis (no ε division); no extra minimum-session rule beyond data in both windows.
9. **Body-fat inputs.** Measurement *roles* are stored in settings: `measurement.role.waist|hips|neck` → typeId. A one-time migration maps them from the seeded types by their original names (case-insensitive) and creates **Neck (cm)** only if no type named "Neck" exists (else maps that one). Settings → Body profile also lets the owner re-pick which measurement is waist/hips/neck, so renaming never silently breaks it. Hidden (inactive) types are still used. "Same day" = same local calendar day, using the latest entry per type that day.
10. **Profile storage:** sex and height live in the Settings table (SettingsRepo, DB-backed), so the existing generic backup already includes them. If sex or height is missing, the Body fat axis shows "Set up body profile" with a button to Settings → Body profile.

## Approaches considered
| Approach | Trade-off | Outcome |
|---|---|---|
| Compute levels on the fly from workouts + measurements; fl_chart RadarChart | No new storage, always consistent with history, no new package | **Chosen** |
| Store daily level snapshots | Enables long history graphs, but redundant data and migration work | Not chosen |
| Hand-drawn radar CustomPainter | Full control, but more code than fl_chart's RadarChart | Not chosen |

## Left to the builder
Exact smoothing constants within the stated rules; layout of the Fitness profile screen and axis detail sheet; radar styling (light/dark).

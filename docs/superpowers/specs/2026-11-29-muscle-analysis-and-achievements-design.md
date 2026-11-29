# Muscle analysis overview & achievements

Date: 2026-11-29 · Status: approved by owner (2026-11-29)

## A. Muscle analysis (Progress → Overview)
**Intent:** see training volume over time and which muscles were worked, at a glance (owner's reference screenshots: weekly volume bars with period/metric toggles; front/back body heat map; per-muscle volume list with highlighted mini-figure, kg bar and sets bar).

**Goals**
1. **Weekly bar chart** — periods 3M / 6M / Year / All; metric toggle **Volume** (kg moved = weight × reps of working sets, user unit), **Duration** (sum of workout durations, finished workouts), **Workouts** (count). Current week highlighted; header "This week 21 624 kg" (or h:mm / count).
2. **Body map ("This week")** — own simplified front + back figure (vector paths, one region per each of the 17 muscles); fill intensity by this week's volume per muscle (0 = base outline colour; 5 steps up to accent); tap → muscle list.
3. **Muscle volume list** — one row per muscle trained in the period: mini figure (front or back, whichever shows the muscle) with that muscle highlighted, **kg bar** and **sets bar** (bars scaled to the top muscle), sorted by kg then sets; period: This week / Last 4 weeks / Last 3 months; tap → contributing exercises with their kg/sets.
4. Crediting: primary muscle full, secondary half (sets and kg), warm-ups excluded, bodyweight/timed sets add sets but 0 kg.

**Non-goals:** finer anatomy than the 17 data muscles; reusing third-party artwork.
**Anti-goal:** copying the reference app's illustrations.

## B. Achievements (Progress → Achievements)
**Intent:** reward a mix of consistency, personal bests, lifetime totals and variety.
**Goals**
- Groups and tiers (bronze/silver/gold where listed):
  - Consistency: workouts 1 / 25 / 100 / 250; streak milestones 5 / 10 / 25 / 50; trained every calendar week for 4 / 12 / 26 consecutive weeks.
  - Personal bests: PRs 1 / 10 / 50 / 100 (a PR = a finished session whose best set beats all earlier sessions for that exercise, per existing best-set rules); bodyweight-relative: bench ≥ 1.0×, squat ≥ 1.5×, deadlift ≥ 2.0× body weight (best e1RM vs latest body weight; hidden until body weight logged).
  - Lifetime totals: kg moved 1 / 10 / 100 / 500 t; cardio hours 1 / 10 / 50; stretching hours 1 / 5 / 20.
  - Variety: distinct exercises logged 10 / 25 / 50; all 10 major muscle groups trained in one calendar week; used Warm-up and Cool-down exercises (≥ 1 each) in one workout.
- Grid screen: earned in colour with date; locked greyed with progress ("64 %", "7/10").
- Unlock celebration card after finishing a workout (like streak milestones); multiple unlocks → one card listing them.
- Backfill on first open: earned dates computed from history (date of the session that crossed the threshold).
- Never revoked. Stored as settings `achievement.<id>` = ISO date (backup includes them).

**Non-goals:** sharing, points/levels, notifications for unlocks.

## Approaches
| Approach | Trade-off | Outcome |
|---|---|---|
| Compute everything from stored workouts/measurements; own vector body map; fl_chart bars | No new tables; consistent with history | **Chosen** |
| Licensed anatomy illustrations | Realistic, but cost/licensing | Not chosen |
| Store achievement progress counters | Faster reads, but drift from history | Not chosen (earned dates stored only) |

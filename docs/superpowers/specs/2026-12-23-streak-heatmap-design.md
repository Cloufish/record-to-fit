# Streak heatmap

Date: 2026-12-23 · Status: approved by owner

## Intent
An Anki-style year heatmap, so the owner can see at a glance how consistently they train, with a stats line underneath.

## Decided
- **Where:** top of Progress → Overview.
- **Grid:** the last 53 weeks, one column per week (Monday on top) and one square per day. Today has an outline, future days in this week are left out, and it opens scrolled to today. Month labels go above the columns and the year below.
- **Shade = sets logged that day:** working sets of finished workouts, by the workout's start date; warm-ups don't count. There are 5 levels: none, then 4 greens split at the quartiles of this year's non-zero days, so the colours adapt to how much you usually do. Tapping a square shows "Mon 3 Dec: 18 sets".
- **Stats:**
  - **Average:** sets per training day, over the grid's year.
  - **Days trained:** the share of the grid's days with a workout, counted from the first workout if that's within the year.
  - **Longest streak:** the longest run of kept planned workouts. It is a new field computed alongside the current streak, under the same rules: rest days are neutral, free skips are neutral, a missed planned day breaks it.
  - **Current streak:** the same number as the 🔥 line on the Workout tab.

## Non-goals
Picking the year, other metrics, and a home-screen widget.

## Tasks
1. `computeStreak` gains `longest`. Tests: run broken by a miss, pending day ignored, and longest ≥ current.
2. `lib/domain/heatmap.dart`: `buildHeatmap(setsPerDay, today)` gives the cells with levels and the stats. Tests: quartile levels, average, percentage from the first workout, and grid shape.
3. `WorkoutRepo.workingSetsPerDay(from, to)` plus `heatmapProvider`, refreshed on workout changes.
4. `StreakHeatmap` widget at the top of Overview. Widget test: stats text, today outline, tap tooltip.

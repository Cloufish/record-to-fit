# Routine Batch Edit Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Select several exercise lines in the routine editor and set sets / reps / duration / weight / rest on all of them at once.

**Architecture:** A pure domain function turns a `BatchEdit` (nullable fields = keep) plus the selected lines into per-line drift companions, applying each field only where it fits the line's type. `RoutineRepo.updateItems` writes them in one transaction. The editor gains a selection mode and a batch sheet.

**Tech Stack:** Flutter, Riverpod, drift.

**Spec:** docs/superpowers/specs/2026-12-20-routine-batch-edit-design.md

## Global Constraints
- Blank/invalid field never overwrites a stored value.
- Reps → rep-type lines only; duration → timed lines only; weight → weightReps/assisted lines only; sets and rest → all.
- Block lines are not selectable.

## Review Focus
- Mixed selection (timed + weighted + bodyweight): each field touches only applicable lines — pinned in Task 1 tests.
- All fields blank → nothing written — Task 1 (`batchEditCompanions` returns empty list).
- Line with a set-type override (timed exercise logged as reps): effective type decides — Task 1.
- Long-press while in selection mode / reorder in selection mode: drag handles and remove buttons hidden — Task 2.
- Selected line removed elsewhere: selection pruned to existing ids — Task 2.

---

### Task 1: Domain + repo

**Files:**
- Create: `lib/domain/routine_batch_edit.dart`
- Modify: `lib/data/routine_repo.dart` (add `updateItems`)
- Test: `test/domain/routine_batch_edit_test.dart`, `test/data/routine_repo_test.dart`

**Interfaces — Produces:**
- `class BatchEdit { final int? sets, reps, seconds, restSeconds; final double? weightKg; bool get isEmpty; }`
- `List<RoutineExercisesCompanion> batchEditCompanions(List<(RoutineExercise, Exercise)> lines, BatchEdit edit)` — one companion per line that changes, fields absent where they don't apply.
- `Future<void> RoutineRepo.updateItems(List<RoutineExercisesCompanion> cs)` — one transaction.

- [ ] Tests: rest only → every line gets restSeconds, nothing else present; seconds → only timed lines; reps → only non-timed lines; weight → only weightReps/assisted lines; empty edit → []; override line uses effective type; updateItems writes all rows.
- [ ] Implement, run `flutter test test/domain/routine_batch_edit_test.dart test/data/routine_repo_test.dart`, commit.

### Task 2: Editor selection mode + batch sheet

**Files:**
- Modify: `lib/ui/routines/routine_editor_screen.dart`
- Create: `lib/ui/routines/batch_edit_sheet.dart`
- Test: `test/ui/routine_batch_edit_ui_test.dart`

- [ ] Selection state `Set<int> _selected` (item ids). Long-press exercise line → select it. While non-empty: tap toggles, leading shows a checkbox, trailing hidden, AppBar title "N selected" with actions Select all (`Icons.select_all`), Edit (`Icons.edit`), close leading; `PopScope` clears selection on back.
- [ ] `BatchEditSheet(lines, unit)`: fields shown only if any selected line uses them; helper text "Applies to K of N" when K < N; Save → `updateItems(batchEditCompanions(...))`, pops `true`; editor clears selection.
- [ ] Widget test: two lines, long-press first, tap second, Edit, enter rest 120, Save → both rows rest 120, other fields unchanged, selection mode exited.
- [ ] Run full `flutter test` and `flutter analyze`, commit.

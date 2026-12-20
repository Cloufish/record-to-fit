# Claude Routine Import Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans. Steps use checkbox (`- [ ]`) syntax.

**Goal:** Import Claude-written routine YAML (from Drive or the clipboard) with a preview.
**Spec:** docs/superpowers/specs/2026-12-20-claude-routine-import-design.md
**Tech Stack:** Flutter, drift, yaml, file_picker.

## Review Focus
- Fenced/pasted text with chat prose around the YAML: only the fenced block is parsed.
- Wrong value types (`sets: "4"`, `sets: four`): readable error naming routine and line.
- Two routines with the same name in one file: second gets " (2)".
- Linked routine missing: error, Import disabled.
- Failure mid-import: transaction rolls back (test with a forced throw).

### Task 1: Parse + resolve (pure) — `lib/domain/routine_import.dart`
- `RoutineImport parseRoutineImport(String text)` (throws `FormatException`).
- `ImportPreview resolveImport(RoutineImport, {required List<Exercise> exercises, required List<RoutineWithItems> routines})`.
- `String normalizeExerciseName(String)`.
- `String claudeInstructions(List<String> exerciseNames)`.
- Tests: example file parses (3 routines, 9/9/13 lines, 4 new); fence unwrap; matching; inferred new exercise; unknown link error; nested block error; name clash suffix; bad types error.

### Task 2: Apply — `lib/data/routine_import_repo.dart`
- `Future<List<int>> applyImport(AppDatabase db, Directory docs, ImportPreview p)` — one transaction.
- Tests: example file applied → routines, blocks, overrides, custom exercises; rollback on failure.

### Task 3: UI — `lib/ui/settings/claude_section.dart`, `lib/ui/settings/routine_import_screen.dart`
- Settings "Claude" header: Copy instructions, Import routines, Export for AI (moved).
- Preview screen: routines, new exercises, warnings, errors; Import button.
- Widget test: paste → preview → import creates routines.

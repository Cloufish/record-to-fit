# Import routines written by Claude

Date: 2026-12-20 · Status: approved by owner (Drive approach)

## Intent
The owner asks Claude (on claude.ai, desktop or phone) for routines in plain words, such as a home-gym workout with warm-up and cool-down stretching. Claude writes them to a YAML file in Google Drive using the Drive connector, and the app imports that file with no typing by hand. The app stays offline: Android's file picker hands it the Drive file.

## Goals
1. **Settings → Claude** section with three entries:
   - **Copy instructions for Claude.** Puts a prompt on the clipboard: the file format, the rules, every exercise name in the app (library and custom), and an instruction to save the result to Drive as `routines.yaml`. It is meant to be pasted once into a Claude Project's instructions, or before a request.
   - **Import routines from Claude.** Choose a file (Drive, Downloads, …) or paste from the clipboard, then see a preview, then tap Import.
   - **Export for AI analysis.** The existing export, moved here.
2. **Format:** the one in `docs/examples/claude-routines-home-gym.yaml`, which mirrors the export.
   - `routines[]` has `name`, `times_per_week`, and `lines[]`.
   - Each line is either `{exercise, sets, reps | seconds_per_set, weight_kg, rest_seconds}` or `{linked_routine}`.
   - `new_exercises[]` has `name`, `type`, `category`, `equipment`, `primary_muscles` and `secondary_muscles`.
   - JSON also works. A fenced ```yaml block pasted from a chat is unwrapped.
3. **Matching:** an exercise name matches an existing exercise when it is equal after lowercasing and removing everything but letters and digits ("Pull-ups" = "Pullups"). A name that doesn't match is created as a custom exercise:
   - Its details come from `new_exercises` if listed there.
   - If not, it gets a type inferred from the line (seconds → timed, weight → weight and reps, else bodyweight reps) and no muscles.
   - A `new_exercises` entry that matches an existing exercise uses the existing one.
4. **Preview:** the routines to create, with line counts; the exercises to be created; and errors. Import is disabled while there are errors.
5. **Linked routines:** `linked_routine` refers to a routine in the same file, or else to an existing routine by name. The current rules apply: no self-links, a linked routine has no blocks of its own, and a routine used as a block has no blocks.
6. **Line targets:** sets default to 3 and rest to 90 s. A line with `seconds_per_set` on a rep exercise is stored with a timed override, and `reps` on a timed exercise with a reps override.
7. Everything is written in one transaction. Existing routines are never changed. A name clash gets " (2)", " (3)" and so on.

## Non-goals
Live access from Claude (an MCP server), editing or replacing existing routines, weekly plan import, and auto-polling Drive.

## Anti-goals
A bad file leaving half an import behind. Silently dropping a line. Duplicating a library exercise because of punctuation.

## Approaches
- **Drive files plus import** (picked): no permission or key, works from Claude on any device.
- MCP server on the phone: live access, but same Wi-Fi and the app open only, and not reachable from claude.ai.
- Cloud MCP plus sync: works everywhere, but it's the largest build and puts data online.

## Builder's calls
- `yaml` becomes a runtime dependency.
- `ExerciseRepo.createCustom` gains an optional `category`.
- Unknown muscle names are ignored, with a warning in the preview.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';

/// The owner's note for an exercise, live.
final exerciseNoteProvider = StreamProvider.autoDispose.family<String?, String>(
  (ref, id) => ref.watch(exerciseRepoProvider).watchNote(id),
);

/// The exercise's note with a tap to edit, or a quiet "Add a note" button
/// when there is none. Used on the workout screen and the exercise page.
class ExerciseNote extends ConsumerWidget {
  const ExerciseNote({super.key, required this.exerciseId});

  final String exerciseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final note = ref.watch(exerciseNoteProvider(exerciseId)).value;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    if (note == null) {
      return Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          key: const Key('exercise-note-add'),
          style: TextButton.styleFrom(
            foregroundColor: scheme.onSurfaceVariant,
            padding: const EdgeInsets.symmetric(horizontal: 4),
            visualDensity: VisualDensity.compact,
          ),
          icon: const Icon(Icons.edit_note, size: 20),
          label: const Text('Add a note'),
          onPressed: () => editExerciseNote(context, ref, exerciseId, null),
        ),
      );
    }
    return Material(
      color: scheme.tertiaryContainer,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        key: const Key('exercise-note'),
        borderRadius: BorderRadius.circular(14),
        onTap: () => editExerciseNote(context, ref, exerciseId, note),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.sticky_note_2_outlined,
                size: 20,
                color: scheme.onTertiaryContainer,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  note,
                  key: const Key('exercise-note-text'),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onTertiaryContainer,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Opens the note editor; Save stores the text (blank clears the note).
Future<void> editExerciseNote(
  BuildContext context,
  WidgetRef ref,
  String exerciseId,
  String? current,
) async {
  final repo = ref.read(exerciseRepoProvider);
  // Not disposed: the dialog still reads it while it animates closed.
  final controller = TextEditingController(text: current ?? '');
  final saved = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Exercise note'),
      content: TextField(
        key: const Key('exercise-note-field'),
        controller: controller,
        autofocus: true,
        minLines: 2,
        maxLines: 6,
        textCapitalization: TextCapitalization.sentences,
        decoration: const InputDecoration(
          hintText: 'Grip, setup, strap hole, what to watch for…',
          border: OutlineInputBorder(),
        ),
      ),
      actions: [
        if (current != null)
          TextButton(
            key: const Key('exercise-note-clear'),
            onPressed: () => Navigator.pop(ctx, ''),
            child: const Text('Remove'),
          ),
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('exercise-note-save'),
          onPressed: () => Navigator.pop(ctx, controller.text),
          child: const Text('Save'),
        ),
      ],
    ),
  );
  if (saved != null) await repo.setNote(exerciseId, saved);
}

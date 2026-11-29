import 'package:material_ui/material_ui.dart';

import '../library/exercise_browser.dart';
import '../library/exercise_detail_screen.dart';

/// Filter state for the picker, independent of the Library tab. Invalidate it
/// before opening the picker so each pick starts with a clean filter.
final pickerFilterProvider = ExerciseFilterProvider(ExerciseFilterNotifier.new);

/// Full-screen exercise picker. Pops with the chosen [Exercise]'s id.
/// With [addToRoutineId] a tap instead opens the exercise page, whose
/// "Add to routine" button adds to that routine and returns here (the picker
/// stays open and pops with nothing).
/// Archived exercises are never listed (the shared list excludes them).
class ExercisePicker extends StatelessWidget {
  const ExercisePicker({super.key, this.addToRoutineId});

  final int? addToRoutineId;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Add exercise')),
      body: ExerciseBrowser(
        filterProvider: pickerFilterProvider,
        onSelect: (e) => addToRoutineId == null
            ? Navigator.of(context).pop(e.id)
            : Navigator.of(context).push<void>(
                MaterialPageRoute<void>(
                  builder: (_) => ExerciseDetailScreen(
                    exerciseId: e.id,
                    addToRoutineId: addToRoutineId,
                  ),
                ),
              ),
      ),
    );
  }
}

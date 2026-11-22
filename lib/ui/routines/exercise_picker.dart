import 'package:material_ui/material_ui.dart';

import '../library/exercise_browser.dart';

/// Filter state for the picker, independent of the Library tab. Invalidate it
/// before opening the picker so each pick starts with a clean filter.
final pickerFilterProvider = ExerciseFilterProvider(ExerciseFilterNotifier.new);

/// Full-screen exercise picker. Pops with the chosen [Exercise]'s id.
/// Archived exercises are never listed (the shared list excludes them).
class ExercisePicker extends StatelessWidget {
  const ExercisePicker({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Add exercise')),
      body: ExerciseBrowser(
        filterProvider: pickerFilterProvider,
        onSelect: (e) => Navigator.of(context).pop(e.id),
      ),
    );
  }
}

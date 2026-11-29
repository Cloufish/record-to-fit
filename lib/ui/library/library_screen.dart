import 'package:material_ui/material_ui.dart';

import 'custom_exercise_form.dart';
import 'exercise_browser.dart';
import 'exercise_detail_screen.dart';

class LibraryScreen extends StatelessWidget {
  const LibraryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Library')),
      floatingActionButton: FloatingActionButton(
        heroTag: null, // both tabs live in the shell's IndexedStack
        tooltip: 'New custom exercise',
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const CustomExerciseForm()),
        ),
        child: const Icon(Icons.add),
      ),
      body: ExerciseBrowser(
        fabClearance: 88,
        filterProvider: exerciseFilterProvider,
        onSelect: (e) => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => ExerciseDetailScreen(exerciseId: e.id),
          ),
        ),
      ),
    );
  }
}

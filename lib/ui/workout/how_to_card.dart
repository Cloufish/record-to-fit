import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/db.dart';
import '../../domain/workout_session.dart';
import '../common/exercise_image.dart';
import '../common/exercise_picture.dart';
import '../library/youtube_link.dart';

/// Collapsible "How to" card for the exercise being done: the muscles it
/// works (or the owner's photos), instructions and a YouTube search. The
/// caller owns whether it is open.
class HowToCard extends ConsumerWidget {
  const HowToCard({
    super.key,
    required this.exercise,
    required this.expanded,
    required this.onToggle,
  });

  final Exercise exercise;
  final bool expanded;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final photos = ownPhotos(exercise);
    return Card(
      key: const Key('how-to-card'),
      margin: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            key: const Key('how-to-toggle'),
            onTap: onToggle,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Expanded(
                    child: Text('How to', style: theme.textTheme.titleMedium),
                  ),
                  Icon(expanded ? Icons.expand_less : Icons.expand_more),
                ],
              ),
            ),
          ),
          if (expanded)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (photos.isNotEmpty)
                    SizedBox(
                      height: 160,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        children: [
                          for (final img in photos)
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: ExerciseImage(
                                  img,
                                  height: 160,
                                  fit: BoxFit.contain,
                                ),
                              ),
                            ),
                        ],
                      ),
                    )
                  else ...[
                    Center(child: ExerciseFigures(exercise, height: 160)),
                    const SizedBox(height: 8),
                    Text(musclesWorked(exercise)),
                  ],
                  const SizedBox(height: 8),
                  for (final (i, step) in exercise.instructions.indexed)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Text('${i + 1}. $step'),
                    ),
                  OutlinedButton.icon(
                    key: const Key('how-to-youtube'),
                    icon: const Icon(Icons.smart_display_outlined),
                    label: const Text('Search on YouTube'),
                    onPressed: () =>
                        searchOnYoutube(context, ref, exercise.name),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Manual How-to open/closed choices for the running workout (exercise id ->
/// open). In memory only; a new workout starts with none.
class HowToOpen extends Notifier<Map<String, bool>> {
  @override
  Map<String, bool> build() {
    ref.watch(workoutSessionProvider.select((s) => s.workoutId));
    return const {};
  }

  void set(String exerciseId, bool open) =>
      state = {...state, exerciseId: open};
}

final howToOpenProvider = NotifierProvider<HowToOpen, Map<String, bool>>(
  HowToOpen.new,
);

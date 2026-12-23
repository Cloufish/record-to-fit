import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../domain/routine_colors.dart';
import '../../domain/workout_session.dart';
import '../common/exercise_image.dart';
import '../routines/color_swatch_row.dart';
import '../routines/routine_editor_screen.dart' show routineTargetSummary;
import '../type.dart';

/// "Up next" strip below the set entry; the expand button
/// opens the whole queue. Hidden once every exercise is finished.
class ExerciseQueue extends ConsumerWidget {
  const ExerciseQueue({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(workoutSessionProvider);
    final cur = session.current;
    if (cur == null || session.exercises.every((e) => e.isFinished)) {
      return const SizedBox.shrink();
    }
    final nextOrder = nextUnfinishedAfter(session);
    final next = nextOrder == null ? null : session.exercises[nextOrder];
    final goTo = ref.read(workoutSessionProvider.notifier).goToExercise;
    final colorIndex = session.routineId == null
        ? null
        : ref.watch(routineColorsProvider).value?[session.routineId];
    final dot = colorIndex == null ? null : routineColorAt(colorIndex);

    // The current exercise is the screen's header; this strip shows what
    // comes after it, with the whole queue one tap away.
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Row(
        children: [
          Expanded(
            child: next == null
                ? const _LastCard(key: Key('queue-next'))
                : _QueueCard(
                    key: const Key('queue-next'),
                    label: 'Up next',
                    dotColor: dot,
                    exercise: next,
                    detail: _target(next),
                    onTap: () => goTo(next.order),
                  ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: IconButton(
              key: const Key('queue-expand'),
              tooltip: 'Show all exercises',
              icon: const Icon(Icons.expand_less),
              onPressed: () => _showQueue(context),
            ),
          ),
        ],
      ),
    );
  }

  static String _target(SessionExercise e) => e.target == null
      ? '${e.plannedSets} sets'
      : routineTargetSummary(e.target!, e.exercise);

  Future<void> _showQueue(BuildContext context) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => const _QueueSheet(),
  );
}

class _Thumb extends StatelessWidget {
  const _Thumb(this.exercise);

  final SessionExercise exercise;

  @override
  Widget build(BuildContext context) {
    const size = 44.0;
    final images = exercise.exercise.images;
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: SizedBox(
        width: size,
        height: size,
        child: images.isEmpty
            ? const Icon(Icons.fitness_center)
            : ExerciseImage(
                images.first,
                width: size,
                height: size,
                cacheWidth: 96,
              ),
      ),
    );
  }
}

class _QueueCard extends StatelessWidget {
  const _QueueCard({
    super.key,
    required this.label,
    required this.exercise,
    required this.detail,
    this.onTap,
    this.dotColor,
  });

  final String label;
  final SessionExercise exercise;
  final String detail;
  final VoidCallback? onTap;
  final Color? dotColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return InkWell(
      onTap: onTap,
      borderRadius: const BorderRadius.horizontal(left: Radius.circular(18)),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Row(
          children: [
            _Thumb(exercise),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (dotColor != null) ...[
                        RoutineColorDot(
                          key: const Key('queue-next-dot'),
                          color: dotColor!,
                          size: 8,
                        ),
                        const SizedBox(width: 6),
                      ],
                      Flexible(
                        child: Text(
                          exercise.group == null
                              ? label
                              : '$label, ${exercise.group}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: labelQuiet(
                            theme.textTheme.labelMedium,
                            color: muted,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    exercise.exercise.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: titleNarrow(19),
                  ),
                  Text(
                    detail,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(color: muted),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LastCard extends StatelessWidget {
  const _LastCard({super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
    child: SizedBox(
      height: 44,
      child: Align(
        alignment: Alignment.centerLeft,
        child: Text('Last exercise', style: titleNarrow(19)),
      ),
    ),
  );
}

class _QueueSheet extends ConsumerWidget {
  const _QueueSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(workoutSessionProvider);
    return SafeArea(
      child: ListView(
        key: const Key('queue-sheet'),
        shrinkWrap: true,
        children: [
          for (final e in session.exercises) ...[
            if (e.group != null &&
                (e.order == 0 ||
                    session.exercises[e.order - 1].group != e.group))
              Padding(
                key: Key('queue-group-${e.order}'),
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Text(
                  e.group!,
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ),
            ListTile(
              key: Key('queue-row-${e.order}'),
              selected: e.order == session.currentOrder,
              leading: _Thumb(e),
              title: Text(e.exercise.name),
              subtitle: Text('${e.workingSetsDone}/${e.plannedSets} sets'),
              trailing: e.isFinished ? const Icon(Icons.check) : null,
              onTap: () {
                ref.read(workoutSessionProvider.notifier).goToExercise(e.order);
                Navigator.of(context).pop();
              },
            ),
          ],
        ],
      ),
    );
  }
}

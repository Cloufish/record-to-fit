import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/db.dart';
import '../../data/providers.dart';
import '../../domain/exercise_filter.dart';
import '../../domain/muscles.dart';
import '../common/exercise_image.dart';
import '../common/labels.dart';
import 'custom_exercise_form.dart';
import 'exercise_detail_screen.dart';

final exerciseListProvider = StreamProvider<List<Exercise>>(
  (ref) => ref.watch(exerciseRepoProvider).watchAll(),
);

class ExerciseFilterNotifier extends Notifier<ExerciseFilter> {
  @override
  ExerciseFilter build() => ExerciseFilter();

  void set(ExerciseFilter f) => state = f;
}

final exerciseFilterProvider =
    NotifierProvider<ExerciseFilterNotifier, ExerciseFilter>(
  ExerciseFilterNotifier.new,
);

class LibraryScreen extends ConsumerWidget {
  const LibraryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = ref.watch(exerciseFilterProvider);
    final notifier = ref.read(exerciseFilterProvider.notifier);
    final all = ref.watch(exerciseListProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Library')),
      floatingActionButton: FloatingActionButton(
        tooltip: 'New custom exercise',
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const CustomExerciseForm()),
        ),
        child: const Icon(Icons.add),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    decoration: const InputDecoration(
                      hintText: 'Search exercises',
                      prefixIcon: Icon(Icons.search),
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    onChanged: (q) => notifier.set(filter.copyWith(query: q)),
                  ),
                ),
                IconButton(
                  tooltip: 'More filters',
                  icon: Badge(
                    isLabelVisible: filter.equipment.isNotEmpty ||
                        filter.categories != ExerciseFilter.strengthCategories,
                    child: const Icon(Icons.tune),
                  ),
                  onPressed: () => showModalBottomSheet<void>(
                    context: context,
                    isScrollControlled: true,
                    builder: (_) => const _MoreFiltersSheet(),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            height: 48,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: [
                for (final g in MuscleGroup.values)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: FilterChip(
                      label: Text(g.label),
                      selected: filter.groups.contains(g),
                      onSelected: (on) {
                        final next = {...filter.groups};
                        on ? next.add(g) : next.remove(g);
                        notifier.set(filter.copyWith(groups: next));
                      },
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: all.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('$e')),
              data: (list) {
                final shown = list.where(filter.matches).toList();
                if (shown.isEmpty) {
                  return const Center(child: Text('No exercises match'));
                }
                return ListView.builder(
                  itemCount: shown.length,
                  itemBuilder: (context, i) => _ExerciseTile(shown[i]),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _MoreFiltersSheet extends ConsumerWidget {
  const _MoreFiltersSheet();

  static const _allCategories = [
    'strength',
    'powerlifting',
    'olympic weightlifting',
    'strongman',
    'plyometrics',
    'cardio',
    'stretching',
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = ref.watch(exerciseFilterProvider);
    final notifier = ref.read(exerciseFilterProvider.notifier);
    final title = Theme.of(context).textTheme.titleMedium;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Equipment', style: title),
            Wrap(
              spacing: 8,
              children: [
                for (final eq in equipmentOptions)
                  FilterChip(
                    label: Text(capitalize(eq)),
                    selected: filter.equipment.contains(eq),
                    onSelected: (on) {
                      final next = {...filter.equipment};
                      on ? next.add(eq) : next.remove(eq);
                      notifier.set(filter.copyWith(equipment: next));
                    },
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Text('Category', style: title),
            Wrap(
              spacing: 8,
              children: [
                for (final c in _allCategories)
                  FilterChip(
                    label: Text(capitalize(c)),
                    selected: filter.categories.contains(c),
                    onSelected: (on) {
                      final next = {...filter.categories};
                      on ? next.add(c) : next.remove(c);
                      notifier.set(filter.copyWith(categories: next));
                    },
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ExerciseTile extends StatelessWidget {
  const _ExerciseTile(this.exercise);

  final Exercise exercise;

  @override
  Widget build(BuildContext context) {
    final muscles = exercise.primaryMuscles.map(capitalize).join(', ');
    return ListTile(
      leading: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: SizedBox(
          width: 56,
          height: 56,
          child: exercise.images.isEmpty
              ? const Icon(Icons.fitness_center)
              : ExerciseImage(
                  exercise.images.first,
                  width: 56,
                  height: 56,
                  cacheWidth: 168,
                ),
        ),
      ),
      title: Text(exercise.name),
      subtitle: Text(
        [muscles, capitalize(exercise.equipment ?? 'other')]
            .where((s) => s.isNotEmpty)
            .join(' · '),
      ),
      trailing: exercise.isCustom ? const Icon(Icons.person, size: 16) : null,
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ExerciseDetailScreen(exerciseId: exercise.id),
        ),
      ),
    );
  }
}

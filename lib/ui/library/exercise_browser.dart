import 'package:flutter/foundation.dart' show setEquals;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/db.dart';
import '../../data/providers.dart';
import '../../domain/exercise_filter.dart';
import '../../domain/muscles.dart';
import '../../domain/popularity.dart';
import '../../domain/routine_phase.dart';
import '../common/exercise_image.dart';
import '../common/labels.dart';

/// Non-archived exercises, shared by the library and the routine picker.
final exerciseListProvider = StreamProvider<List<Exercise>>(
  (ref) => ref.watch(exerciseRepoProvider).watchAll(),
);

class ExerciseFilterNotifier extends Notifier<ExerciseFilter> {
  @override
  ExerciseFilter build() => ExerciseFilter();

  void set(ExerciseFilter f) => state = f;
}

typedef ExerciseFilterProvider =
    NotifierProvider<ExerciseFilterNotifier, ExerciseFilter>;

/// Filter state for the Library tab.
final exerciseFilterProvider = ExerciseFilterProvider(
  ExerciseFilterNotifier.new,
);

/// Search box, muscle-group chips, "more filters" sheet and the filtered
/// exercise list. Each host passes its own [filterProvider] so filter state
/// is independent, and decides what tapping an exercise does via [onSelect].
class ExerciseBrowser extends ConsumerWidget {
  const ExerciseBrowser({
    super.key,
    required this.filterProvider,
    required this.onSelect,
  });

  final ExerciseFilterProvider filterProvider;
  final void Function(Exercise) onSelect;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = ref.watch(filterProvider);
    final notifier = ref.read(filterProvider.notifier);
    final all = ref.watch(exerciseListProvider);
    final sort = ref.watch(librarySortProvider).value ?? LibrarySort.popular;
    final usage = ref.watch(usageCountsProvider).value ?? const {};
    final curated = ref.watch(curatedPopularityProvider).value ?? const {};
    final tags = ref.watch(routinePhaseTagsProvider).value ?? const {};

    return Column(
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
              PopupMenuButton<LibrarySort>(
                tooltip: 'Sort',
                icon: const Icon(Icons.sort),
                initialValue: sort,
                onSelected: (s) =>
                    ref.read(settingsRepoProvider).setLibrarySort(s),
                itemBuilder: (_) => [
                  for (final s in LibrarySort.values)
                    PopupMenuItem(value: s, child: Text(s.label)),
                ],
              ),
              IconButton(
                tooltip: 'More filters',
                icon: Badge(
                  isLabelVisible:
                      filter.equipment.isNotEmpty ||
                      !setEquals(
                        filter.categories,
                        ExerciseFilter.allCategories,
                      ),
                  child: const Icon(Icons.tune),
                ),
                onPressed: () => showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => _MoreFiltersSheet(filterProvider),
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
              for (final p in RoutinePhase.values)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: FilterChip(
                    label: Text(p.label),
                    selected: filter.phases.contains(p),
                    onSelected: (on) {
                      final next = {...filter.phases};
                      on ? next.add(p) : next.remove(p);
                      notifier.set(filter.copyWith(phases: next));
                    },
                  ),
                ),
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
              final shown = sortExercises(
                list.where((e) => filter.matches(e, tags: tags)).toList(),
                sort: sort,
                usage: usage,
                curated: curated,
              );
              if (shown.isEmpty) {
                return const Center(child: Text('No exercises match'));
              }
              return ListView.builder(
                itemCount: shown.length,
                itemBuilder: (context, i) => _ExerciseTile(
                  shown[i],
                  stars: popularityOf(shown[i], curated),
                  used: usage[shown[i].id] ?? 0,
                  phases: phasesFor(shown[i].id, tags),
                  onTap: () => onSelect(shown[i]),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _MoreFiltersSheet extends ConsumerWidget {
  const _MoreFiltersSheet(this.filterProvider);

  final ExerciseFilterProvider filterProvider;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = ref.watch(filterProvider);
    final notifier = ref.read(filterProvider.notifier);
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
                for (final c in ExerciseFilter.allCategories)
                  FilterChip(
                    label: Text(categoryLabel(c)),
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
  const _ExerciseTile(
    this.exercise, {
    required this.stars,
    required this.used,
    required this.phases,
    required this.onTap,
  });

  final Exercise exercise;
  final int stars;

  /// Workouts in the last 90 days that included it; hidden when zero.
  final int used;
  final Set<RoutinePhase> phases;
  final VoidCallback onTap;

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
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            [
              [
                categoryLabel(exercise.category),
                for (final p in RoutinePhase.values)
                  if (phases.contains(p)) p.label,
              ].join(' · '),
              muscles,
              capitalize(exercise.equipment ?? 'other'),
            ].where((s) => s.isNotEmpty).join(' · '),
          ),
          Row(
            children: [
              const Icon(Icons.star, size: 14, color: Colors.amber),
              Text(' $stars'),
              if (used > 0) ...[const Text(' · '), Text('Used $used×')],
            ],
          ),
        ],
      ),
      trailing: exercise.isCustom ? const Icon(Icons.person, size: 16) : null,
      onTap: onTap,
    );
  }
}

import 'package:flutter/foundation.dart' show setEquals;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/db.dart';
import '../../data/providers.dart';
import '../../data/settings_repo.dart';
import '../common/body_map.dart';
import '../../domain/exercise_filter.dart';
import '../../domain/muscles.dart';
import '../../domain/popularity.dart';
import '../../domain/routine_phase.dart';
import '../common/exercise_drawing.dart';
import '../common/exercise_image.dart';
import '../common/exercise_picture.dart';
import '../common/labels.dart';
import '../common/insets.dart';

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
    this.fabClearance = 0,
  });

  final ExerciseFilterProvider filterProvider;
  final void Function(Exercise) onSelect;

  /// Extra bottom space so a floating button never covers the last item.
  final double fabClearance;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = ref.watch(filterProvider);
    final notifier = ref.read(filterProvider.notifier);
    final all = ref.watch(exerciseListProvider);
    final sort = ref.watch(librarySortProvider).value ?? LibrarySort.popular;
    final usage = ref.watch(usageCountsProvider).value ?? const {};
    final curated = ref.watch(curatedPopularityProvider).value ?? const {};
    final tags = ref.watch(routinePhaseTagsProvider).value ?? const {};
    final favs = ref.watch(favoritesProvider).value ?? const <String>{};
    final view = ref.watch(libraryViewProvider).value ?? LibraryView.grid;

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
              IconButton(
                tooltip: view == LibraryView.grid ? 'List view' : 'Grid view',
                icon: Icon(
                  view == LibraryView.grid ? Icons.view_list : Icons.grid_view,
                ),
                onPressed: () => ref
                    .read(settingsRepoProvider)
                    .setLibraryView(
                      view == LibraryView.grid
                          ? LibraryView.list
                          : LibraryView.grid,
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
            ],
          ),
        ),
        _IconStrip(filter: filter, onChanged: notifier.set),
        Expanded(
          child: all.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Center(child: Text('$e')),
            data: (list) {
              final shown = sortExercises(
                list
                    .where(
                      (e) => filter.matches(e, tags: tags, favorites: favs),
                    )
                    .toList(),
                sort: sort,
                usage: usage,
                curated: curated,
              );
              if (shown.isEmpty) {
                return const Center(child: Text('No exercises match'));
              }
              if (view == LibraryView.list) {
                return ListView.builder(
                  padding: withBottomInset(
                    context,
                    EdgeInsets.only(bottom: fabClearance),
                  ),
                  itemCount: shown.length,
                  itemBuilder: (context, i) => _ExerciseTile(
                    shown[i],
                    stars: popularityOf(shown[i], curated),
                    used: usage[shown[i].id] ?? 0,
                    phases: phasesFor(shown[i].id, tags),
                    onTap: () => onSelect(shown[i]),
                  ),
                );
              }
              return GridView.builder(
                padding: withBottomInset(
                  context,
                  EdgeInsets.fromLTRB(12, 12, 12, 12 + fabClearance),
                ),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  childAspectRatio: 0.85,
                ),
                itemCount: shown.length,
                itemBuilder: (context, i) => _ExerciseCard(
                  shown[i],
                  stars: popularityOf(shown[i], curated),
                  used: usage[shown[i].id] ?? 0,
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

/// Favourites toggle, one icon per muscle group, then Cardio and Stretching.
class _IconStrip extends StatelessWidget {
  const _IconStrip({required this.filter, required this.onChanged});

  final ExerciseFilter filter;
  final void Function(ExerciseFilter) onChanged;

  bool _categoryOn(String c) =>
      filter.categories.length < ExerciseFilter.allCategories.length &&
      filter.categories.contains(c);

  /// Same semantics as the groups: none selected = everything shown.
  void _toggleCategory(String c) {
    final all = ExerciseFilter.allCategories;
    final current = filter.categories.length == all.length
        ? <String>{}
        : {...filter.categories};
    current.contains(c) ? current.remove(c) : current.add(c);
    onChanged(filter.copyWith(categories: current.isEmpty ? all : current));
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 64,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        children: [
          _StripButton(
            tooltip: 'Favourites only',
            selected: filter.favoritesOnly,
            onTap: () => onChanged(
              filter.copyWith(favoritesOnly: !filter.favoritesOnly),
            ),
            child: Icon(
              filter.favoritesOnly ? Icons.favorite : Icons.favorite_border,
              size: 28,
            ),
          ),
          for (final g in MuscleGroup.values)
            _StripButton(
              tooltip: 'Filter ${g.label}',
              selected: filter.groups.contains(g),
              onTap: () {
                final next = {...filter.groups};
                next.contains(g) ? next.remove(g) : next.add(g);
                onChanged(filter.copyWith(groups: next));
              },
              child: BodyMap.group(g, height: 44),
            ),
          _StripButton(
            tooltip: 'Cardio',
            selected: _categoryOn('cardio'),
            onTap: () => _toggleCategory('cardio'),
            child: const Icon(Icons.directions_run, size: 28),
          ),
          _StripButton(
            tooltip: 'Stretching',
            selected: _categoryOn('stretching'),
            onTap: () => _toggleCategory('stretching'),
            child: const Icon(Icons.self_improvement, size: 28),
          ),
        ],
      ),
    );
  }
}

class _StripButton extends StatelessWidget {
  const _StripButton({
    required this.tooltip,
    required this.selected,
    required this.onTap,
    required this.child,
  });

  final String tooltip;
  final bool selected;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 4),
      child: Tooltip(
        message: tooltip,
        child: Semantics(
          button: true,
          selected: selected,
          label: tooltip,
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: onTap,
            child: Container(
              width: 48,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                color: selected ? scheme.primaryContainer : null,
                border: Border.all(
                  color: selected ? scheme.primary : scheme.outlineVariant,
                ),
              ),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

class _ExerciseCard extends StatelessWidget {
  const _ExerciseCard(
    this.exercise, {
    required this.stars,
    required this.used,
    required this.onTap,
  });

  final Exercise exercise;
  final int stars;
  final int used;
  final VoidCallback onTap;

  /// The owner's photo, the drawing, or the muscles worked. The text below names
  /// them.
  Widget _picture() {
    final photo = ownPhotos(exercise).firstOrNull;
    if (photo != null) return ExerciseImage(photo, cacheWidth: 400);
    final drawing = drawingsOf(exercise).firstOrNull;
    if (drawing != null) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
        child: DrawingFrame(drawing, longestSide: 200, cropped: true),
      );
    }
    return ExcludeSemantics(
      child: Padding(
        padding: const EdgeInsets.only(top: 12),
        child: LayoutBuilder(
          builder: (_, box) => ExerciseFigures(exercise, height: box.maxHeight),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muscle = exercise.primaryMuscles
        .map(Muscle.fromDb)
        .whereType<Muscle>()
        .firstOrNull;
    final groupLabel = muscle == null
        ? categoryLabel(exercise.category)
        : groupOf(muscle).label;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _picture(),
                  Positioned(
                    top: 0,
                    right: 0,
                    child: FavoriteButton(exerciseId: exercise.id),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    exercise.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall,
                  ),
                  Text(groupLabel, style: theme.textTheme.bodySmall),
                  Row(
                    children: [
                      const Icon(Icons.star, size: 14, color: Colors.amber),
                      Text(' $stars'),
                      if (used > 0) ...[const Text(' · '), Text('Used $used×')],
                    ],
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

/// Heart toggle writing `favorite.<id>`; reactive via [favoritesProvider].
class FavoriteButton extends ConsumerWidget {
  const FavoriteButton({super.key, required this.exerciseId});

  final String exerciseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fav =
        ref.watch(favoritesProvider).value?.contains(exerciseId) ?? false;
    return IconButton(
      tooltip: fav ? 'Remove favourite' : 'Favourite',
      icon: Icon(
        fav ? Icons.favorite : Icons.favorite_border,
        color: fav ? Colors.redAccent : null,
      ),
      onPressed: () =>
          ref.read(settingsRepoProvider).setFavorite(exerciseId, !fav),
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
      leading: ExerciseThumb(exercise),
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
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (exercise.isCustom) const Icon(Icons.person, size: 16),
          FavoriteButton(exerciseId: exercise.id),
        ],
      ),
      onTap: onTap,
    );
  }
}

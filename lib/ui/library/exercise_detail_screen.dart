import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/db.dart';
import '../../data/providers.dart';
import '../../domain/bodyweight_load.dart';
import '../../domain/set_type.dart';
import '../common/exercise_image.dart';
import '../common/exercise_picture.dart';
import '../common/exercise_note.dart';
import '../common/labels.dart';
import '../type.dart';
import 'add_to_routine_sheet.dart';
import 'exercise_browser.dart' show FavoriteButton;
import 'exercise_progress_chart.dart';
import 'exercise_records_card.dart';
import 'youtube_link.dart';
import '../common/insets.dart';

final exerciseProvider = FutureProvider.autoDispose.family<Exercise, String>(
  (ref, id) => ref.watch(exerciseRepoProvider).get(id),
);

class ExerciseDetailScreen extends ConsumerWidget {
  const ExerciseDetailScreen({
    required this.exerciseId,
    this.addToRoutineId,
    super.key,
  });

  final String exerciseId;

  /// Picker mode: the routine being edited. The page then offers a single
  /// bottom "Add to routine" action that adds to this routine and pops.
  final int? addToRoutineId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(exerciseProvider(exerciseId));
    return Scaffold(
      appBar: AppBar(
        actions: [
          if (async.value != null) FavoriteButton(exerciseId: exerciseId),
          if (async.value case final e?
              when addToRoutineId == null && !e.archived)
            IconButton(
              tooltip: 'Add to routine',
              icon: const Icon(Icons.playlist_add),
              onPressed: () => showAddToRoutineSheet(context, ref, e),
            ),
          if (async.value?.isCustom ?? false)
            IconButton(
              tooltip: 'Delete exercise',
              icon: const Icon(Icons.delete_outline),
              onPressed: () => _confirmDelete(context, ref),
            ),
        ],
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
        data: (e) =>
            _Body(exercise: e, showAddToRoutine: addToRoutineId == null),
      ),
      bottomNavigationBar: addToRoutineId != null && async.value != null
          ? SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: _PickerAddButton(
                  exercise: async.value!,
                  routineId: addToRoutineId!,
                ),
              ),
            )
          : null,
    );
  }

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete exercise?'),
        content: const Text(
          'If it appears in past workouts or routines it is hidden instead, '
          'so your history is kept.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await ref.read(exerciseRepoProvider).deleteCustom(exerciseId);
    if (context.mounted) Navigator.of(context).pop();
  }
}

class _Body extends ConsumerWidget {
  const _Body({required this.exercise, required this.showAddToRoutine});

  final Exercise exercise;
  final bool showAddToRoutine;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final photos = ownPhotos(exercise);
    return ListView(
      padding: withBottomInset(context, const EdgeInsets.all(16)),
      children: [
        if (photos.isNotEmpty)
          _AnimatedPictures(images: photos)
        else
          ExerciseFigures(exercise, height: 220),
        const SizedBox(height: 20),
        Text(
          exercise.name,
          key: const Key('exercise-title'),
          style: titleNarrow(32, color: theme.colorScheme.onSurface),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 28,
          runSpacing: 12,
          children: [
            _fact(
              theme,
              'Works',
              exercise.primaryMuscles.map(capitalize).join(', '),
            ),
            if (exercise.secondaryMuscles.isNotEmpty)
              _fact(
                theme,
                'Also',
                exercise.secondaryMuscles.map(capitalize).join(', '),
              ),
            _fact(
              theme,
              'Equipment',
              capitalize(exercise.equipment ?? 'other'),
            ),
            _fact(theme, 'Category', capitalize(exercise.category)),
          ],
        ),
        const SizedBox(height: 18),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (showAddToRoutine && !exercise.archived)
              FilledButton.tonalIcon(
                icon: const Icon(Icons.playlist_add),
                label: const Text('Add to routine'),
                onPressed: () => showAddToRoutineSheet(context, ref, exercise),
              ),
            OutlinedButton.icon(
              icon: const Icon(Icons.smart_display_outlined),
              label: const Text('Search on YouTube'),
              onPressed: () => searchOnYoutube(context, ref, exercise.name),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ExerciseNote(exerciseId: exercise.id),
        const SizedBox(height: 12),
        DropdownButtonFormField<SetType>(
          initialValue: exercise.setType,
          decoration: const InputDecoration(
            labelText: 'Set type',
            border: OutlineInputBorder(),
          ),
          items: [
            for (final t in SetType.values)
              DropdownMenuItem(value: t, child: Text(setTypeLabel(t))),
          ],
          onChanged: (t) async {
            if (t == null) return;
            await ref.read(exerciseRepoProvider).setSetType(exercise.id, t);
            ref.invalidate(exerciseProvider(exercise.id));
          },
        ),
        if (exercise.setType != SetType.weightReps) ...[
          const SizedBox(height: 12),
          _ShareField(exercise: exercise),
        ],
        const SizedBox(height: 16),
        ExerciseProgressChart(
          exerciseId: exercise.id,
          setType: exercise.setType,
        ),
        ExerciseRecordsCard(exerciseId: exercise.id, setType: exercise.setType),
        if (exercise.instructions.isNotEmpty) ...[
          const SizedBox(height: 24),
          Text(
            'Instructions',
            style: vary(theme.textTheme.titleMedium, weight: 680),
          ),
          const SizedBox(height: 10),
          for (final (i, step) in exercise.instructions.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 28,
                    child: Text(
                      '${i + 1}',
                      style: numeralStyle(17, color: theme.colorScheme.primary),
                    ),
                  ),
                  Expanded(child: Text(step, style: theme.textTheme.bodyLarge)),
                ],
              ),
            ),
        ],
      ],
    );
  }

  Widget _fact(ThemeData theme, String label, String value) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        label,
        style: labelQuiet(
          theme.textTheme.labelMedium,
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
      const SizedBox(height: 2),
      Text(value, style: vary(theme.textTheme.bodyLarge, weight: 600)),
    ],
  );
}

/// Shows the owner's photos one at a time, alternating (start / end) every
/// second while this page is the visible route; a pause button stops it.
/// A single picture stays static and has no button.
class _AnimatedPictures extends StatefulWidget {
  const _AnimatedPictures({required this.images});

  final List<String> images;

  @override
  State<_AnimatedPictures> createState() => _AnimatedPicturesState();
}

class _AnimatedPicturesState extends State<_AnimatedPictures> {
  int _frame = 0;
  bool _playing = true;
  Timer? _timer;

  bool get _animated => widget.images.length > 1;

  @override
  void initState() {
    super.initState();
    _syncTimer();
  }

  void _syncTimer() {
    _timer?.cancel();
    _timer = null;
    if (_animated && _playing) {
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        // A covered route has its tickers muted: hold the frame there.
        if (!mounted || !TickerMode.valuesOf(context).enabled) return;
        setState(() => _frame = (_frame + 1) % widget.images.length);
      });
    }
  }

  @override
  void didUpdateWidget(_AnimatedPictures old) {
    super.didUpdateWidget(old);
    if (old.images.length != widget.images.length) {
      _frame = 0;
      _syncTimer();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final i = _frame % widget.images.length;
    return Stack(
      alignment: Alignment.bottomRight,
      children: [
        SizedBox(
          height: 220,
          width: double.infinity,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: ExerciseImage(
              widget.images[i],
              key: ValueKey('frame-$i'),
              height: 220,
              fit: BoxFit.contain,
            ),
          ),
        ),
        if (_animated)
          IconButton(
            tooltip: _playing ? 'Pause animation' : 'Play animation',
            icon: Icon(_playing ? Icons.pause_circle : Icons.play_circle),
            onPressed: () {
              setState(() => _playing = !_playing);
              _syncTimer();
            },
          ),
      ],
    );
  }
}

/// Picker-mode bottom action. Busy-guarded so a double tap adds once and pops
/// once.
class _PickerAddButton extends ConsumerStatefulWidget {
  const _PickerAddButton({required this.exercise, required this.routineId});

  final Exercise exercise;
  final int routineId;

  @override
  ConsumerState<_PickerAddButton> createState() => _PickerAddButtonState();
}

class _PickerAddButtonState extends ConsumerState<_PickerAddButton> {
  bool _busy = false;

  Future<void> _add() async {
    if (_busy) return;
    setState(() => _busy = true);
    final exercise = widget.exercise;
    final repo = ref.read(routineRepoProvider);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    try {
      if (await repo.containsExercise(widget.routineId, exercise.id)) {
        final name = (await repo.get(widget.routineId)).routine.name;
        if (!mounted) return;
        if (!await confirmAddAgain(context, exercise.name, name)) return;
      }
      await repo.addExercise(widget.routineId, exercise.id);
      if (!mounted) return;
      navigator.pop();
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text('Added ${exercise.name}')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => FilledButton.icon(
    icon: const Icon(Icons.playlist_add),
    label: const Text('Add to routine'),
    onPressed: _busy ? null : _add,
  );
}

/// Share of body weight this exercise moves, 0-100 % in steps of 5.
class _ShareField extends ConsumerWidget {
  const _ShareField({required this.exercise});

  final Exercise exercise;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final owned = ref.watch(bodyWeightSharesProvider).value;
    if (owned == null) return const SizedBox.shrink();
    final share = owned[exercise.id] ?? defaultShareFor(exercise.name);
    final pct = (share * 20).round() * 5;
    return DropdownButtonFormField<int>(
      key: ValueKey('share-$pct'),
      initialValue: pct,
      decoration: InputDecoration(
        labelText: 'Body weight share',
        helperText: owned.containsKey(exercise.id) ? null : 'Default',
        border: const OutlineInputBorder(),
      ),
      items: [
        for (var p = 0; p <= 100; p += 5)
          DropdownMenuItem(value: p, child: Text('$p %')),
      ],
      onChanged: (p) {
        if (p == null) return;
        ref.read(settingsRepoProvider).setShare(exercise.id, p / 100);
      },
    );
  }
}

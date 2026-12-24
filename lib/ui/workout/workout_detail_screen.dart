import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/db.dart';
import '../../data/providers.dart';
import '../../domain/duration_format.dart';
import '../../domain/prefill.dart';
import '../../domain/set_type.dart';
import '../../domain/units.dart';
import '../../platform/reminder_scheduler.dart';
import '../common/labels.dart';
import '../common/stat_numeral.dart';
import '../type.dart';
import 'set_entry.dart';
import 'workout_providers.dart';
import 'workout_summary_screen.dart';
import '../common/insets.dart';

String describeSet(WorkoutSet s, WeightUnit unit) {
  final text = switch (s.setType) {
    SetType.timed => formatDuration(s.seconds ?? 0),
    SetType.weightReps =>
      '${s.weightKg == null ? '-' : formatWeight(s.weightKg!, unit)} × ${s.reps ?? 0}',
    SetType.bodyweightReps =>
      '${s.reps ?? 0} reps${s.weightKg == null ? '' : ' + ${formatWeight(s.weightKg!, unit)}'}',
    SetType.assisted =>
      '${s.reps ?? 0} reps, ${s.weightKg == null ? '-' : formatWeight(s.weightKg!, unit)} assist',
  };
  final withRpe = s.rpe == null ? text : '$text @ ${formatRpe(s.rpe!)}';
  return s.isWarmup ? '$withRpe (warm-up)' : withRpe;
}

/// A finished workout: edit or delete sets, change the date, or delete it.
class WorkoutDetailScreen extends ConsumerStatefulWidget {
  const WorkoutDetailScreen({super.key, required this.workoutId});

  final int workoutId;

  @override
  ConsumerState<WorkoutDetailScreen> createState() => _State();
}

class _State extends ConsumerState<WorkoutDetailScreen> {
  Workout? _workout;
  List<WorkoutSet> _sets = const [];
  Map<String, String> _names = const {};
  WeightUnit? _unit;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final db = ref.read(databaseProvider);
    final repo = ref.read(workoutRepoProvider);
    final unit = await ref.read(settingsRepoProvider).weightUnit();
    final workout = await (db.select(
      db.workouts,
    )..where((w) => w.id.equals(widget.workoutId))).getSingleOrNull();
    final sets = await repo.setsFor(widget.workoutId);
    final exercises = await db.select(db.exercises).get();
    if (!mounted) return;
    setState(() {
      _unit = unit;
      _workout = workout;
      _sets = sets;
      _names = {for (final e in exercises) e.id: e.name};
    });
  }

  Future<void> _edit(WorkoutSet s) async {
    final unit = _unit!;
    final values = await showDialog<SetValues>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(_names[s.exerciseId] ?? 'Set'),
        content: SetEntry(
          type: s.setType,
          initial: SetValues(
            weightKg: s.weightKg,
            reps: s.reps,
            seconds: s.seconds,
            rpe: s.rpe,
          ),
          unit: unit,
          showWarmupToggle: false,
          trackRpe: ref.watch(trackRpeProvider).value ?? true,
          doneLabel: 'Save',
          onDone: (v, {warmup = false}) => Navigator.of(ctx).pop(v),
        ),
      ),
    );
    if (values == null) return;
    await ref
        .read(workoutRepoProvider)
        .updateSet(
          WorkoutSetsCompanion(
            id: Value(s.id),
            weightKg: Value(values.weightKg),
            reps: Value(values.reps),
            seconds: Value(values.seconds),
            rpe: Value(values.rpe),
          ),
        );
    await _load();
  }

  Future<void> _delete(WorkoutSet s) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete set?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const Key('confirm-delete-set'),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await ref.read(workoutRepoProvider).deleteSet(s.id);
    await _load();
  }

  Future<void> _changeDate() async {
    final w = _workout!;
    final picked = await showDatePicker(
      context: context,
      initialDate: w.startedAt,
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
    );
    if (picked == null) return;
    await ref.read(workoutRepoProvider).moveWorkout(w.id, picked);
    if (mounted) requestReminderRebuildFromUi(ref);
    await _load();
  }

  Future<void> _deleteWorkout() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete workout?'),
        content: const Text('This removes the workout and all its sets.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await ref.read(workoutRepoProvider).discard(widget.workoutId);
    if (mounted) requestReminderRebuildFromUi(ref);
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _editNote(Workout w) async {
    // Not disposed: the dialog still reads it while it animates closed.
    final controller = TextEditingController(text: w.note ?? '');
    final saved = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Workout note'),
        content: TextField(
          key: const Key('workout-note-field'),
          controller: controller,
          autofocus: true,
          minLines: 2,
          maxLines: 6,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            hintText: 'How did it go? Sleep, energy, pain…',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const Key('workout-note-save'),
            onPressed: () => Navigator.of(ctx).pop(controller.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (saved == null) return;
    await ref.read(workoutRepoProvider).setNote(w.id, saved);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final w = _workout;
    final unit = _unit;
    if (unit == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Workout')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    if (w == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Workout')),
        body: const Center(child: Text('Workout not found')),
      );
    }
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final muted = scheme.onSurfaceVariant;
    final groups = <String, List<WorkoutSet>>{};
    for (final s in _sets) {
      groups.putIfAbsent('${s.exerciseOrder}|${s.exerciseId}', () => []).add(s);
    }
    final kg = ref.watch(workoutVolumeKgProvider(w.id)).value ?? 0;
    final working = _sets.where((s) => !s.isWarmup).length;
    final volume = formatVolume(kg, unit);
    final duration = w.finishedAt == null
        ? null
        : summaryDuration(w.finishedAt!.difference(w.startedAt));

    return Scaffold(
      appBar: AppBar(
        actions: [
          if (w.finishedAt != null)
            IconButton(
              key: const Key('open-summary'),
              tooltip: 'Summary',
              icon: const Icon(Icons.insights),
              onPressed: () async {
                await Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => WorkoutSummaryScreen(
                      workoutId: w.id,
                      afterFinish: false,
                    ),
                  ),
                );
                await _load();
              },
            ),
          IconButton(
            key: const Key('change-date'),
            tooltip: 'Change date',
            icon: const Icon(Icons.event),
            onPressed: _changeDate,
          ),
          IconButton(
            key: const Key('delete-workout'),
            tooltip: 'Delete workout',
            icon: const Icon(Icons.delete_outline),
            onPressed: _deleteWorkout,
          ),
        ],
      ),
      body: ListView(
        padding: withBottomInset(
          context,
          const EdgeInsets.fromLTRB(20, 0, 20, 20),
        ),
        children: [
          Text(
            w.routineName ?? 'Workout',
            style: titleNarrow(32, color: scheme.onSurface),
          ),
          const SizedBox(height: 4),
          Text(
            longDateTime(w.startedAt, DateTime.now()),
            key: const Key('workout-date'),
            style: theme.textTheme.bodyMedium?.copyWith(color: muted),
          ),
          const SizedBox(height: 20),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (duration != null) ...[
                StatNumeral(
                  key: const Key('detail-duration'),
                  value: duration.$1,
                  unit: duration.$2,
                  size: 36,
                ),
                const SizedBox(width: 28),
              ],
              StatNumeral(
                key: const Key('detail-sets'),
                value: '$working',
                unit: working == 1 ? 'set' : 'sets',
                size: 36,
              ),
              if (kg > 0) ...[
                const SizedBox(width: 28),
                Flexible(
                  child: StatNumeral(
                    key: const Key('detail-volume'),
                    value: volume.substring(0, volume.lastIndexOf(' ')),
                    unit: unit.name,
                    size: 36,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 20),
          Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: scheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: scheme.outlineVariant),
            ),
            child: Material(
              type: MaterialType.transparency,
              child: ListTile(
                key: const Key('workout-note'),
                leading: const Icon(Icons.sticky_note_2_outlined),
                title: Text(w.note ?? 'Add a note'),
                textColor: w.note == null ? muted : null,
                onTap: () => _editNote(w),
              ),
            ),
          ),
          for (final entry in groups.entries) ...[
            const SizedBox(height: 24),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Text(
                    _names[entry.value.first.exerciseId] ??
                        entry.value.first.exerciseId,
                    style: titleNarrow(21, color: scheme.onSurface),
                  ),
                ),
                Text(
                  exerciseSetsLabel(entry.value),
                  style: labelQuiet(theme.textTheme.labelLarge, color: muted),
                ),
              ],
            ),
            const SizedBox(height: 6),
            for (final (i, s) in entry.value.indexed)
              _SetRow(
                number: i + 1,
                text: describeSet(s, unit),
                warmup: s.isWarmup,
                onTap: () => _edit(s),
                onDelete: () => _delete(s),
              ),
          ],
        ],
      ),
    );
  }
}

/// "3 sets", or "3 sets + 1 warm-up".
String exerciseSetsLabel(List<WorkoutSet> sets) {
  final warm = sets.where((s) => s.isWarmup).length;
  final work = sets.length - warm;
  final main = work == 1 ? '1 set' : '$work sets';
  if (warm == 0) return main;
  return '$main + $warm warm-up${warm == 1 ? '' : 's'}';
}

/// One logged set: its number, what was done, and a quiet delete.
class _SetRow extends StatelessWidget {
  const _SetRow({
    required this.number,
    required this.text,
    required this.warmup,
    required this.onTap,
    required this.onDelete,
  });

  final int number;
  final String text;
  final bool warmup;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final muted = scheme.onSurfaceVariant;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          children: [
            SizedBox(
              width: 32,
              child: Text(
                '$number',
                style: numeralStyle(18, color: warmup ? muted : scheme.primary),
              ),
            ),
            Expanded(
              child: Text(
                text,
                style: vary(
                  theme.textTheme.bodyLarge?.copyWith(
                    color: warmup ? muted : scheme.onSurface,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                  weight: warmup ? 400 : 560,
                ),
              ),
            ),
            IconButton(
              tooltip: 'Delete set',
              iconSize: 20,
              visualDensity: VisualDensity.compact,
              color: muted,
              icon: const Icon(Icons.close),
              onPressed: onDelete,
            ),
          ],
        ),
      ),
    );
  }
}

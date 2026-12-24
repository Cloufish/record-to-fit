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

  /// "45 min · 1 240 kg": duration once finished, total volume once any.
  String? _summary(Workout w, WeightUnit unit) {
    final kg = ref.watch(workoutVolumeKgProvider(w.id)).value ?? 0;
    final parts = [
      if (w.finishedAt != null)
        '${w.finishedAt!.difference(w.startedAt).inMinutes} min',
      if (kg > 0) formatVolume(kg, unit),
    ];
    return parts.isEmpty ? null : parts.join(' · ');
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
    final groups = <String, List<WorkoutSet>>{};
    for (final s in _sets) {
      groups.putIfAbsent('${s.exerciseOrder}|${s.exerciseId}', () => []).add(s);
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(w.routineName ?? 'Workout'),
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
        padding: withBottomInset(context, EdgeInsets.zero),
        children: [
          ListTile(
            title: Text(formatDateTime(w.startedAt)),
            subtitle: _summary(w, unit) == null
                ? null
                : Text(_summary(w, unit)!),
          ),
          ListTile(
            key: const Key('workout-note'),
            leading: const Icon(Icons.sticky_note_2_outlined),
            title: Text(w.note ?? 'Add a note'),
            textColor: w.note == null
                ? Theme.of(context).colorScheme.onSurfaceVariant
                : null,
            onTap: () => _editNote(w),
          ),
          for (final entry in groups.entries) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: Text(
                _names[entry.value.first.exerciseId] ??
                    entry.value.first.exerciseId,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            for (final s in entry.value)
              ListTile(
                dense: true,
                title: Text(describeSet(s, unit)),
                onTap: () => _edit(s),
                trailing: IconButton(
                  tooltip: 'Delete set',
                  icon: const Icon(Icons.close),
                  onPressed: () => _delete(s),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

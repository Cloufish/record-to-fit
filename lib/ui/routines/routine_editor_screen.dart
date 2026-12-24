import 'package:drift/drift.dart' show Value;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/auto_move_service.dart';
import '../../data/db.dart';
import '../../data/providers.dart';
import '../../data/routine_repo.dart';
import '../../data/settings_repo.dart';
import '../../domain/duration_format.dart';
import '../../domain/routine_set_type.dart';
import '../../domain/set_type.dart';
import '../../domain/units.dart';
import '../common/exercise_image.dart';
import '../type.dart';
import '../common/reps_seconds_toggle.dart';
import '../common/volume_panel.dart';
import '../progress/volume_providers.dart';
import 'batch_edit_sheet.dart';
import 'color_swatch_row.dart';
import 'exercise_picker.dart';
import 'routines_screen.dart';
import '../common/insets.dart';

/// "2:00" style rest display.
String formatRest(int seconds) =>
    '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';

/// "4 sets × 8", "3 × 30 s" or "4 sets".
String routineTargetSummary(RoutineExercise item, Exercise exercise) {
  if (effectiveLineType(item, exercise) == SetType.timed) {
    return '${item.targetSets} × ${formatDuration(item.targetSeconds ?? 30)}';
  }
  if (item.targetReps != null) {
    return '${item.targetSets} sets × ${item.targetReps}';
  }
  return '${item.targetSets} sets';
}

/// "4 sets × 8 · rest 2:00", "3 × 30 s · rest 1:30" or "4 sets · rest 2:00".
String routineItemSummary(RoutineExercise item, Exercise exercise) =>
    '${routineTargetSummary(item, exercise)} · rest ${formatRest(item.restSeconds)}';

String _exerciseCount(int n) => '$n ${n == 1 ? 'exercise' : 'exercises'}';

/// "A", "A and B" or "A, B and C" with [sep] before the last name.
String _joinNames(List<String> names, String sep) => sep == ' and '
    ? (names.length < 2
          ? names.join()
          : '${names.sublist(0, names.length - 1).join(', ')} and ${names.last}')
    : names.join(sep);

class RoutineEditorScreen extends ConsumerStatefulWidget {
  const RoutineEditorScreen({super.key, required this.routineId});

  final int routineId;

  @override
  ConsumerState<RoutineEditorScreen> createState() =>
      _RoutineEditorScreenState();
}

class _RoutineEditorScreenState extends ConsumerState<RoutineEditorScreen> {
  TextEditingController? _name;

  /// Exercise line ids picked for a batch edit; non-empty = selection mode.
  final _selected = <int>{};

  void _toggle(int itemId) => setState(() {
    if (!_selected.remove(itemId)) _selected.add(itemId);
  });

  Future<void> _batchEdit(RoutineWithItems data) async {
    final lines = [
      for (final line in data.items)
        if (_selected.contains(line.$1.id)) line,
    ];
    if (lines.isEmpty) return;
    final unit = await ref.read(settingsRepoProvider).weightUnit();
    if (!mounted) return;
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => BatchEditSheet(lines: lines, unit: unit),
    );
    if (saved == true && mounted) setState(_selected.clear);
  }

  @override
  void dispose() {
    _name?.dispose();
    super.dispose();
  }

  Future<void> _addExercise() async {
    ref.invalidate(pickerFilterProvider);
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => ExercisePicker(addToRoutineId: widget.routineId),
      ),
    );
  }

  Future<void> _addBlock(
    RoutineWithItems data,
    List<RoutineWithItems> all,
  ) async {
    final linked = {for (final (_, l) in data.blocks) l.routine.id};
    final eligible = [
      for (final r in all)
        if (r.routine.id != data.routine.id &&
            r.blocks.isEmpty &&
            !linked.contains(r.routine.id))
          r,
    ];
    final picked = await showModalBottomSheet<int>(
      context: context,
      builder: (ctx) => SafeArea(
        child: eligible.isEmpty
            ? const Padding(
                padding: EdgeInsets.all(24),
                child: Text('No routines available to link'),
              )
            : ListView(
                shrinkWrap: true,
                children: [
                  for (final r in eligible)
                    ListTile(
                      title: Text(r.routine.name),
                      subtitle: Text(_exerciseCount(r.items.length)),
                      onTap: () => Navigator.of(ctx).pop(r.routine.id),
                    ),
                ],
              ),
      ),
    );
    if (picked == null || !mounted) return;
    try {
      await ref.read(routineRepoProvider).addBlock(widget.routineId, picked);
    } on ArgumentError catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('${e.message}')));
    }
  }

  Future<void> _delete(String name) async {
    final parents = await ref
        .read(routineRepoProvider)
        .parentsOf(widget.routineId);
    if (!mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete routine?'),
        content: Text(
          parents.isEmpty
              ? 'Past workouts are kept.'
              : '$name is used in '
                    '${_joinNames([for (final p in parents) p.name], ' and ')}. '
                    'Delete it and remove it from those routines?',
        ),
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
    if (ok != true || !mounted) return;
    final nav = Navigator.of(context);
    await ref.read(routineRepoProvider).delete(widget.routineId);
    nav.pop();
  }

  @override
  Widget build(BuildContext context) {
    final repo = ref.read(routineRepoProvider);
    final all = ref.watch(routinesProvider);
    final data = all.value
        ?.where((r) => r.routine.id == widget.routineId)
        .firstOrNull;
    if (data == null) {
      return Scaffold(
        appBar: AppBar(),
        body: all.isLoading
            ? const Center(child: CircularProgressIndicator())
            : const Center(child: Text('Routine not found')),
      );
    }
    final routine = data.routine;
    _name ??= TextEditingController(text: routine.name);
    final setSeconds =
        ref.watch(setSecondsProvider).value ?? SettingsRepo.defaultSetSeconds;
    final ratios = ref.watch(estimateRatiosProvider).value ?? const {};
    final estimate = routineEstimateText(data, setSeconds, ratios);
    final lines = linesOf(data);
    final usedIn = [
      for (final r in all.value ?? const <RoutineWithItems>[])
        if (r.blocks.any((b) => b.$2.routine.id == routine.id)) r.routine.name,
    ];
    final totalSets = expandedSetCount(data);
    final exerciseCount = expandedExerciseCount(data);
    // Lines removed meanwhile drop out of the selection.
    _selected.retainAll({for (final (item, _) in data.items) item.id});
    final selecting = _selected.isNotEmpty;

    return PopScope(
      canPop: !selecting,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(_selected.clear);
      },
      child: Scaffold(
        appBar: selecting
            ? AppBar(
                leading: IconButton(
                  tooltip: 'Cancel selection',
                  icon: const Icon(Icons.close),
                  onPressed: () => setState(_selected.clear),
                ),
                title: Text('${_selected.length} selected'),
                actions: [
                  IconButton(
                    tooltip: 'Select all',
                    icon: const Icon(Icons.select_all),
                    onPressed: () => setState(
                      () => _selected.addAll([
                        for (final (item, _) in data.items) item.id,
                      ]),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Edit selected',
                    icon: const Icon(Icons.edit),
                    onPressed: () => _batchEdit(data),
                  ),
                ],
              )
            : AppBar(
                title: const Text('Edit routine'),
                actions: [
                  IconButton(
                    tooltip: 'Delete routine',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => _delete(routine.name),
                  ),
                ],
              ),
        body: ReorderableListView.builder(
          padding: withBottomInset(context, const EdgeInsets.only(bottom: 24)),
          buildDefaultDragHandles: false,
          header: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Column(
              children: [
                if (estimate != null)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(
                        '$estimate · $exerciseCount '
                        '${exerciseCount == 1 ? 'exercise' : 'exercises'} · '
                        '$totalSets ${totalSets == 1 ? 'set' : 'sets'}',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ),
                  ),
                TextField(
                  controller: _name,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Name',
                    border: OutlineInputBorder(),
                  ),
                  onChanged: (v) {
                    final name = v.trim();
                    if (name.isNotEmpty) repo.rename(routine.id, name);
                  },
                ),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerLeft,
                  child: ColorSwatchRow(
                    selected:
                        ref.watch(routineColorsProvider).value?[routine.id] ??
                        -1,
                    onChanged: (i) => ref
                        .read(settingsRepoProvider)
                        .setRoutineColorIndex(routine.id, i),
                  ),
                ),
                _AutoMoveSwitch(routineId: routine.id),
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Expanded(child: Text('Times per week')),
                    IconButton(
                      tooltip: 'Fewer times per week',
                      icon: const Icon(Icons.remove),
                      onPressed: routine.timesPerWeek > 1
                          ? () => repo.setTimesPerWeek(
                              routine.id,
                              routine.timesPerWeek - 1,
                            )
                          : null,
                    ),
                    Text(
                      '${routine.timesPerWeek}',
                      style: numeralStyle(
                        22,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                    IconButton(
                      tooltip: 'More times per week',
                      icon: const Icon(Icons.add),
                      onPressed: routine.timesPerWeek < 7
                          ? () => repo.setTimesPerWeek(
                              routine.id,
                              routine.timesPerWeek + 1,
                            )
                          : null,
                    ),
                  ],
                ),
              ],
            ),
          ),
          footer: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(8),
                child: Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    TextButton.icon(
                      onPressed: _addExercise,
                      icon: const Icon(Icons.add),
                      label: const Text('Add exercise'),
                    ),
                    if (usedIn.isEmpty)
                      TextButton.icon(
                        onPressed: () => _addBlock(data, all.value!),
                        icon: const Icon(Icons.link),
                        label: const Text('Add routine block'),
                      )
                    else
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Text(
                          'Used inside ${_joinNames(usedIn, ', ')}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                  ],
                ),
              ),
              const Divider(),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Muscles per week (all routines)',
                    style: vary(
                      Theme.of(context).textTheme.titleMedium,
                      weight: 680,
                    ),
                  ),
                ),
              ),
              Consumer(
                builder: (context, ref, _) {
                  final planned = ref.watch(plannedVolumeProvider);
                  final thresholds = ref.watch(thresholdsProvider);
                  if (!planned.hasValue || !thresholds.hasValue) {
                    return const SizedBox.shrink();
                  }
                  return VolumePanel(
                    key: const Key('volumePanel'),
                    sets: planned.value!,
                    thresholds: thresholds.value!,
                  );
                },
              ),
            ],
          ),
          itemCount: lines.length,
          onReorderItem: (oldIndex, newIndex) {
            final order = [...lines];
            order.insert(newIndex, order.removeAt(oldIndex));
            repo.reorder(routine.id, order);
          },
          itemBuilder: (context, i) {
            final line = lines[i];
            if (line case BlockLine(:final block, :final linked)) {
              final name = linked.routine.name;
              final minutes = routineEstimateText(linked, setSeconds, ratios);
              return ListTile(
                key: ValueKey('block-${block.id}'),
                title: Text(
                  '🔗 $name · ${_exerciseCount(linked.items.length)}'
                  '${minutes == null ? '' : ' · $minutes'}',
                ),
                enabled: !selecting,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) =>
                        RoutineEditorScreen(routineId: linked.routine.id),
                  ),
                ),
                trailing: selecting
                    ? null
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: 'Remove $name',
                            icon: const Icon(Icons.close),
                            onPressed: () => repo.removeBlock(block.id),
                          ),
                          ReorderableDragStartListener(
                            index: i,
                            child: const Icon(Icons.drag_handle),
                          ),
                        ],
                      ),
              );
            }
            final ExerciseLine(:item, :exercise) = line as ExerciseLine;
            if (selecting) {
              final on = _selected.contains(item.id);
              return ListTile(
                key: ValueKey(item.id),
                selected: on,
                leading: Checkbox(
                  value: on,
                  onChanged: (_) => _toggle(item.id),
                ),
                title: Text(exercise.name),
                subtitle: Text(routineItemSummary(item, exercise)),
                onTap: () => _toggle(item.id),
              );
            }
            return ListTile(
              key: ValueKey(item.id),
              onLongPress: () => _toggle(item.id),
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
              subtitle: Text(routineItemSummary(item, exercise)),
              onTap: () async {
                final unit = await ref.read(settingsRepoProvider).weightUnit();
                if (!context.mounted) return;
                await showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => _ItemEditSheet(
                    item: item,
                    exercise: exercise,
                    unit: unit,
                  ),
                );
              },
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: 'Remove ${exercise.name}',
                    icon: const Icon(Icons.close),
                    onPressed: () => repo.removeItem(item.id),
                  ),
                  ReorderableDragStartListener(
                    index: i,
                    child: const Icon(Icons.drag_handle),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _ItemEditSheet extends ConsumerStatefulWidget {
  const _ItemEditSheet({
    required this.item,
    required this.exercise,
    required this.unit,
  });

  final WeightUnit unit;
  final RoutineExercise item;
  final Exercise exercise;

  @override
  ConsumerState<_ItemEditSheet> createState() => _ItemEditSheetState();
}

class _ItemEditSheetState extends ConsumerState<_ItemEditSheet> {
  late final _sets = TextEditingController(text: '${widget.item.targetSets}');
  late final _reps = TextEditingController(
    text: '${widget.item.targetReps ?? ''}',
  );
  late final _minutes = TextEditingController(
    text: widget.item.targetSeconds == null
        ? ''
        : '${widget.item.targetSeconds! ~/ 60}',
  );
  late final _seconds = TextEditingController(
    text: widget.item.targetSeconds == null
        ? ''
        : '${widget.item.targetSeconds! % 60}',
  );
  late final _rest = TextEditingController(text: '${widget.item.restSeconds}');
  late final String _initialWeightText = () {
    final kg = widget.item.targetWeightKg;
    if (kg == null) return '';
    var t = toDisplay(kg, widget.unit).toStringAsFixed(1);
    if (t.endsWith('.0')) t = t.substring(0, t.length - 2);
    return t;
  }();
  late final _weight = TextEditingController(text: _initialWeightText);

  late SetType _type = effectiveLineType(widget.item, widget.exercise);
  bool get _hasWeight =>
      _type == SetType.weightReps || _type == SetType.assisted;

  @override
  void dispose() {
    for (final c in [_sets, _reps, _minutes, _seconds, _rest, _weight]) {
      c.dispose();
    }
    super.dispose();
  }

  void _switchType(SetType t) => setState(() {
    _type = t;
    // A row that never had a duration starts from the 30 s default.
    if (t == SetType.timed &&
        _minutes.text.trim().isEmpty &&
        _seconds.text.trim().isEmpty) {
      _minutes.text = '0';
      _seconds.text = '30';
    }
  });

  Future<void> _save() async {
    final unit = widget.unit;
    final sets = int.tryParse(_sets.text.trim());
    final rest = int.tryParse(_rest.text.trim());
    final reps = int.tryParse(_reps.text.trim());
    final mins = int.tryParse(_minutes.text.trim()) ?? 0;
    final secs = int.tryParse(_seconds.text.trim()) ?? 0;
    final total = mins * 60 + secs;
    // An out-of-range or empty duration keeps what was stored.
    final seconds = secs <= 59 && total > 0
        ? total
        : (widget.item.targetSeconds ?? 30);
    final weight = double.tryParse(_weight.text.trim().replaceAll(',', '.'));
    final timed = _type == SetType.timed;
    // Both targets stay on the row; only the active one is rewritten, so
    // switching Reps | Seconds and back restores the other.
    await ref
        .read(routineRepoProvider)
        .updateItem(
          RoutineExercisesCompanion(
            id: Value(widget.item.id),
            targetSets: Value(
              sets != null && sets > 0 ? sets : widget.item.targetSets,
            ),
            restSeconds: Value(
              rest != null && rest >= 0 ? rest : widget.item.restSeconds,
            ),
            setType: Value(lineTypeToStore(_type, widget.exercise.setType)),
            targetReps: timed ? const Value.absent() : Value(reps),
            targetSeconds: timed ? Value(seconds) : const Value.absent(),
            // Only rewrite the weight if the user changed the text, so a
            // plain re-save never drifts the stored kg value.
            targetWeightKg: timed
                ? const Value.absent()
                : !_hasWeight
                ? const Value(null)
                : _weight.text.trim() == _initialWeightText
                ? const Value.absent()
                : Value(weight != null ? toKg(weight, unit) : null),
          ),
        );
    if (mounted) Navigator.of(context).pop();
  }

  Widget _field(TextEditingController c, String label, {bool decimal = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: c,
        keyboardType: TextInputType.numberWithOptions(decimal: decimal),
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final unit = widget.unit;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.exercise.name,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 12),
              RepsSecondsToggle(
                key: const Key('line-type'),
                exerciseType: widget.exercise.setType,
                value: _type,
                onChanged: _switchType,
              ),
              const SizedBox(height: 12),
              _field(_sets, 'Sets'),
              if (_type == SetType.timed)
                Row(
                  children: [
                    Expanded(child: _field(_minutes, 'Minutes per set')),
                    const SizedBox(width: 12),
                    Expanded(child: _field(_seconds, 'Seconds (0-59)')),
                  ],
                )
              else
                _field(_reps, 'Target reps (optional)'),
              if (_hasWeight)
                _field(
                  _weight,
                  'Target weight (${unit.name}, optional)',
                  decimal: true,
                ),
              _field(_rest, 'Rest (seconds)'),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton(
                  onPressed: () => _save(),
                  child: const Text('Save'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Whether a missed workout of this routine moves to the next free day.
class _AutoMoveSwitch extends ConsumerWidget {
  const _AutoMoveSwitch({required this.routineId});

  final int routineId;

  @override
  Widget build(BuildContext context, WidgetRef ref) => SwitchListTile(
    key: const Key('routine-auto-move'),
    contentPadding: EdgeInsets.zero,
    title: const Text('Move to the next free day if missed'),
    value: !(ref.watch(autoMoveExcludedProvider).value ?? {}).contains(
      routineId,
    ),
    onChanged: (on) =>
        ref.read(settingsRepoProvider).setRoutineAutoMove(routineId, on),
  );
}

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../data/workout_summary_loader.dart';
import '../../domain/units.dart';
import '../../domain/workout_summary.dart';
import '../common/insets.dart';
import '../common/labels.dart';
import '../common/stat_numeral.dart';
import '../type.dart';
import 'workout_detail_screen.dart' show describeSet;
import 'workout_providers.dart';

/// The summary of finished workout [id]; null when it is not finished.
final workoutSummaryProvider = FutureProvider.autoDispose
    .family<WorkoutSummary?, int>((ref, id) async {
      final repo = ref.watch(workoutRepoProvider);
      return loadWorkoutSummary(
        repo,
        id,
        shares: await ref.watch(bodyWeightSharesProvider.future),
        bodyWeights: await ref.watch(bodyWeightHistoryProvider.future),
        unit: await ref.watch(weightUnitProvider.future),
      );
    });

/// "47" min below an hour, "1:12" h from an hour.
(String, String) summaryDuration(Duration d) {
  final m = d.isNegative ? 0 : d.inMinutes;
  if (m < 60) return ('$m', 'min');
  return ('${m ~/ 60}:${(m % 60).toString().padLeft(2, '0')}', 'h');
}

/// "+420 kg vs last time", "−120 kg vs last time" or "Same volume as last
/// time"; null without an earlier workout of the routine.
String? volumeChangeText(double? changeKg, WeightUnit unit) {
  if (changeKg == null) return null;
  final shown = toDisplay(changeKg, unit).round();
  if (shown == 0) return 'Same volume as last time';
  final sign = shown > 0 ? '+' : '−';
  return '$sign${formatVolume(changeKg.abs(), unit)} vs last time';
}

/// Shown after Finish: what the workout amounted to, records set, and a
/// note for later (it goes into the export for Claude).
class WorkoutSummaryScreen extends ConsumerStatefulWidget {
  const WorkoutSummaryScreen({
    super.key,
    required this.workoutId,
    this.afterFinish = true,
  });

  final int workoutId;

  /// Shown right after Finish (titled so); false when opened from history.
  final bool afterFinish;

  @override
  ConsumerState<WorkoutSummaryScreen> createState() => _State();
}

class _State extends ConsumerState<WorkoutSummaryScreen> {
  final _note = TextEditingController();
  bool _noteSeeded = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _saveNote() =>
      ref.read(workoutRepoProvider).setNote(widget.workoutId, _note.text);

  Future<void> _close() async {
    await _saveNote();
    if (mounted) Navigator.of(context).pop();
  }

  /// Right after Finish: posts the workout (with its note) to the webhook,
  /// then shows the receiver's reply or why it failed. Captures what it
  /// needs now, since it runs after this screen is gone.
  Future<void> Function() _deliverer() {
    if (!widget.afterFinish) return () async {};
    final messenger = ScaffoldMessenger.maybeOf(context);
    final service = ref.read(webhookServiceProvider);
    return () async {
      try {
        final outcomes = await service.flush();
        if (outcomes.isEmpty) return;
        final last = outcomes.last;
        final text = last.ok
            ? last.reply
            : 'Workout not sent to the webhook: ${last.error} '
                  'It will be retried.';
        if (text == null) return;
        messenger?.showSnackBar(SnackBar(content: Text(text)));
      } catch (_) {
        // Delivery is best effort; the queue keeps the workout.
      }
    };
  }

  @override
  Widget build(BuildContext context) {
    final summary = ref.watch(workoutSummaryProvider(widget.workoutId));
    final unit = ref.watch(weightUnitProvider).value ?? WeightUnit.kg;
    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) return;
        final deliver = _deliverer();
        _saveNote().then((_) => deliver());
      },
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: !widget.afterFinish,
          title: Text(widget.afterFinish ? 'Workout finished' : 'Summary'),
        ),
        body: summary.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('Could not load summary: $e')),
          data: (s) {
            if (s == null) {
              return const Center(child: Text('This workout is not finished.'));
            }
            if (!_noteSeeded) {
              _noteSeeded = true;
              _note.text = s.note ?? '';
            }
            return _body(context, s, unit);
          },
        ),
      ),
    );
  }

  Widget _body(BuildContext context, WorkoutSummary s, WeightUnit unit) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final muted = scheme.onSurfaceVariant;
    final (durValue, durUnit) = summaryDuration(s.duration);
    final volume = formatVolume(s.volumeKg, unit);
    final volumeNumber = volume.substring(0, volume.lastIndexOf(' '));
    final change = volumeChangeText(s.volumeChangeKg, unit);

    return ListView(
      key: const Key('summary-list'),
      padding: withBottomInset(
        context,
        const EdgeInsets.fromLTRB(20, 4, 20, 20),
      ),
      children: [
        Text(
          s.title,
          key: const Key('summary-title'),
          style: titleNarrow(32, color: scheme.onSurface),
        ),
        const SizedBox(height: 4),
        Text(
          formatDateTime(s.startedAt),
          style: theme.textTheme.bodyMedium?.copyWith(color: muted),
        ),
        const SizedBox(height: 24),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            StatNumeral(
              key: const Key('summary-duration'),
              value: durValue,
              unit: durUnit,
            ),
            const SizedBox(width: 28),
            StatNumeral(
              key: const Key('summary-sets'),
              value: '${s.workingSets}',
              unit: s.workingSets == 1 ? 'set' : 'sets',
            ),
            const SizedBox(width: 28),
            Flexible(
              child: StatNumeral(
                key: const Key('summary-volume'),
                value: volumeNumber,
                unit: unit.name,
              ),
            ),
          ],
        ),
        if (change != null) ...[
          const SizedBox(height: 8),
          Text(
            change,
            key: const Key('summary-change'),
            style: vary(
              theme.textTheme.bodyLarge?.copyWith(
                color: (s.volumeChangeKg ?? 0) > 0 ? scheme.primary : muted,
              ),
              weight: 600,
            ),
          ),
        ],
        if (s.records.isNotEmpty) ...[
          const SizedBox(height: 28),
          _heading(
            context,
            s.records.length == 1
                ? 'New record'
                : '${s.records.length} new records',
          ),
          const SizedBox(height: 8),
          Container(
            key: const Key('summary-records'),
            decoration: BoxDecoration(
              color: scheme.primaryContainer,
              borderRadius: BorderRadius.circular(18),
            ),
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 14,
              children: [
                for (final MapEntry(key: name, value: rs) in _byExercise(
                  s.records,
                ).entries)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.emoji_events,
                        color: scheme.onPrimaryContainer,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name,
                              style: titleNarrow(
                                19,
                                color: scheme.onPrimaryContainer,
                              ),
                            ),
                            for (final r in rs)
                              Text(
                                '${r.title}: ${r.value}',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: scheme.onPrimaryContainer,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 28),
        _heading(context, 'Exercises'),
        for (final e in s.exercises)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(e.exercise.name, style: titleNarrow(19)),
                      Text(
                        e.best == null
                            ? 'Warm-up only'
                            : 'Best: ${describeSet(e.best!, unit)}',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: muted,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  '${e.workingSets}',
                  style: numeralStyle(28, color: scheme.onSurface),
                ),
                const SizedBox(width: 4),
                Text(
                  e.workingSets == 1 ? 'set' : 'sets',
                  style: labelQuiet(theme.textTheme.labelLarge, color: muted),
                ),
              ],
            ),
          ),
        const SizedBox(height: 20),
        TextField(
          key: const Key('summary-note'),
          controller: _note,
          minLines: 2,
          maxLines: 5,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            labelText: 'Note',
            hintText: 'How did it go? Sleep, energy, pain…',
            helperText: 'Goes into the export for Claude.',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 24),
        FilledButton(
          key: const Key('summary-done'),
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(56),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
          ),
          onPressed: _close,
          child: const Text('Done'),
        ),
      ],
    );
  }

  static Map<String, List<SummaryRecord>> _byExercise(
    List<SummaryRecord> records,
  ) {
    final out = <String, List<SummaryRecord>>{};
    for (final r in records) {
      out.putIfAbsent(r.exerciseName, () => []).add(r);
    }
    return out;
  }

  Widget _heading(BuildContext context, String text) => Text(
    text,
    style: vary(Theme.of(context).textTheme.titleMedium, weight: 680),
  );
}

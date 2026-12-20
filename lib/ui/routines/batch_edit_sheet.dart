import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/db.dart';
import '../../data/providers.dart';
import '../../domain/routine_batch_edit.dart';
import '../../domain/units.dart';

/// Sets the same values on several routine lines. Every field starts blank
/// and a blank field keeps each line's own value. Pops `true` once saved.
class BatchEditSheet extends ConsumerStatefulWidget {
  const BatchEditSheet({super.key, required this.lines, required this.unit});

  final List<(RoutineExercise, Exercise)> lines;
  final WeightUnit unit;

  @override
  ConsumerState<BatchEditSheet> createState() => _BatchEditSheetState();
}

class _BatchEditSheetState extends ConsumerState<BatchEditSheet> {
  final _sets = TextEditingController();
  final _reps = TextEditingController();
  final _minutes = TextEditingController();
  final _seconds = TextEditingController();
  final _weight = TextEditingController();
  final _rest = TextEditingController();

  late final _counts = batchApplicability(widget.lines);

  @override
  void dispose() {
    for (final c in [_sets, _reps, _minutes, _seconds, _weight, _rest]) {
      c.dispose();
    }
    super.dispose();
  }

  int? _int(TextEditingController c, {int min = 0}) {
    final v = int.tryParse(c.text.trim());
    return v != null && v >= min ? v : null;
  }

  /// Minutes + seconds; null when both are blank or the value is invalid.
  int? _duration() {
    if (_minutes.text.trim().isEmpty && _seconds.text.trim().isEmpty) {
      return null;
    }
    final mins = int.tryParse(_minutes.text.trim()) ?? 0;
    final secs = int.tryParse(_seconds.text.trim()) ?? 0;
    final total = mins * 60 + secs;
    return mins >= 0 && secs >= 0 && secs <= 59 && total > 0 ? total : null;
  }

  double? _weightKg() {
    final w = double.tryParse(_weight.text.trim().replaceAll(',', '.'));
    return w != null && w >= 0 ? toKg(w, widget.unit) : null;
  }

  Future<void> _save() async {
    final edit = BatchEdit(
      sets: _int(_sets, min: 1),
      reps: _int(_reps, min: 1),
      seconds: _duration(),
      weightKg: _weightKg(),
      restSeconds: _int(_rest),
    );
    if (!edit.isEmpty) {
      await ref
          .read(routineRepoProvider)
          .updateItems(batchEditCompanions(widget.lines, edit));
    }
    if (mounted) Navigator.of(context).pop(true);
  }

  String? _applies(int k) {
    final n = widget.lines.length;
    return k < n ? 'Applies to $k of $n' : null;
  }

  Widget _field(
    TextEditingController c,
    String label, {
    String? helper,
    bool decimal = false,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextField(
      controller: c,
      keyboardType: TextInputType.numberWithOptions(decimal: decimal),
      decoration: InputDecoration(
        labelText: label,
        hintText: 'Keep',
        helperText: helper,
        border: const OutlineInputBorder(),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final n = widget.lines.length;
    final durationHelper = _applies(_counts.seconds);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Edit $n ${n == 1 ? 'exercise' : 'exercises'}',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 4),
              Text(
                'Blank fields keep each exercise\'s own value.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
              _field(_sets, 'Sets'),
              if (_counts.reps > 0)
                _field(_reps, 'Target reps', helper: _applies(_counts.reps)),
              if (_counts.seconds > 0) ...[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: _field(_minutes, 'Minutes per set')),
                    const SizedBox(width: 12),
                    Expanded(child: _field(_seconds, 'Seconds (0-59)')),
                  ],
                ),
                if (durationHelper != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12, left: 12),
                    child: Text(
                      durationHelper,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
              ],
              if (_counts.weight > 0)
                _field(
                  _weight,
                  'Target weight (${widget.unit.name})',
                  helper: _applies(_counts.weight),
                  decimal: true,
                ),
              _field(_rest, 'Rest (seconds)'),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton(
                  onPressed: _save,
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

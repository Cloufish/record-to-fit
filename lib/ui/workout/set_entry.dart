import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/prefill.dart';
import '../../domain/set_type.dart';
import '../../domain/units.dart';

String _fmt(double v) {
  final s = v.toStringAsFixed(1);
  return s.endsWith('.0') ? s.substring(0, s.length - 2) : s;
}

/// Entry fields for one set, shaped by [type]. Weights are shown and typed in
/// [unit] and reported to [onDone] in kg.
///
/// Callers must have the resolved [unit] before building this: the fields are
/// seeded once in `initState`.
class SetEntry extends StatefulWidget {
  const SetEntry({
    super.key,
    required this.type,
    required this.initial,
    required this.unit,
    required this.onDone,
    this.busy = false,
    this.locked = false,
    this.showWarmupToggle = true,
    this.doneLabel = 'Done',
  });

  final SetType type;
  final SetValues initial;
  final WeightUnit unit;
  final void Function(SetValues, {bool warmup}) onDone;

  /// Disables Done while a previous completion is still in flight.
  final bool busy;

  /// Rest is running: fields are greyed out and Done is hidden.
  final bool locked;
  final bool showWarmupToggle;
  final String doneLabel;

  @override
  State<SetEntry> createState() => SetEntryState();
}

class SetEntryState extends State<SetEntry> {
  late final TextEditingController _weight;
  late final TextEditingController _reps;
  late final TextEditingController _seconds;
  late final String _seededWeight;
  bool _warmup = false;

  /// Parses a typed weight, accepting a decimal comma. Null when malformed.
  static double? _parse(String text) =>
      double.tryParse(text.trim().replaceAll(',', '.'));

  bool get _weightInvalid {
    final text = _weight.text.trim();
    return text.isNotEmpty && _parse(text) == null;
  }

  bool get _hasWeight => widget.type != SetType.timed;
  bool get _hasReps => widget.type != SetType.timed;

  @override
  void initState() {
    super.initState();
    final kg = widget.initial.weightKg;
    _seededWeight = kg == null ? '' : _fmt(toDisplay(kg, widget.unit));
    _weight = TextEditingController(text: _seededWeight)
      ..addListener(() => setState(() {}));
    _reps = TextEditingController(text: widget.initial.reps?.toString() ?? '');
    _seconds = TextEditingController(
      text: widget.initial.seconds?.toString() ?? '',
    );
  }

  @override
  void dispose() {
    _weight.dispose();
    _reps.dispose();
    _seconds.dispose();
    super.dispose();
  }

  String get _weightLabel {
    final u = widget.unit.name;
    return switch (widget.type) {
      SetType.bodyweightReps => 'Added weight ($u)',
      SetType.assisted => 'Assistance ($u)',
      _ => 'Weight ($u)',
    };
  }

  void _step(int direction) {
    final step = widget.unit == WeightUnit.kg ? 2.5 : 5.0;
    final current = _parse(_weight.text) ?? 0;
    final next = (current + direction * step).clamp(0, 9999).toDouble();
    setState(() => _weight.text = _fmt(next));
  }

  double? _weightKg() {
    final text = _weight.text.trim();
    if (text.isEmpty) return null;
    // Untouched: hand back the exact stored value rather than a lb round trip.
    if (text == _seededWeight && widget.initial.weightKg != null) {
      return widget.initial.weightKg;
    }
    final v = _parse(text);
    return v == null ? null : toKg(v, widget.unit);
  }

  /// What Done would submit right now, or null while the fields are invalid.
  /// The controller's Complete set uses this so it logs exactly the same.
  ({SetValues values, bool warmup})? get pending {
    if (_weightInvalid) return null;
    final values = widget.type == SetType.timed
        ? SetValues(seconds: int.tryParse(_seconds.text.trim()))
        : SetValues(
            weightKg: _weightKg(),
            reps: int.tryParse(_reps.text.trim()),
          );
    return (values: values, warmup: _warmup);
  }

  void _done() {
    final p = pending;
    if (p != null) widget.onDone(p.values, warmup: p.warmup);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_hasWeight)
          Row(
            children: [
              IconButton.filledTonal(
                key: const Key('weight-minus'),
                tooltip: 'Decrease weight',
                onPressed: widget.locked ? null : () => _step(-1),
                icon: const Icon(Icons.remove),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  key: const Key('weight-field'),
                  enabled: !widget.locked,
                  controller: _weight,
                  textAlign: TextAlign.center,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                  ],
                  decoration: InputDecoration(
                    labelText: _weightLabel,
                    errorText: _weightInvalid ? 'Not a number' : null,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filledTonal(
                key: const Key('weight-plus'),
                tooltip: 'Increase weight',
                onPressed: widget.locked ? null : () => _step(1),
                icon: const Icon(Icons.add),
              ),
            ],
          ),
        if (_hasReps) ...[
          const SizedBox(height: 12),
          TextField(
            key: const Key('reps-field'),
            enabled: !widget.locked,
            controller: _reps,
            textAlign: TextAlign.center,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: const InputDecoration(labelText: 'Reps'),
          ),
        ],
        if (widget.type == SetType.timed)
          TextField(
            key: const Key('seconds-field'),
            enabled: !widget.locked,
            controller: _seconds,
            textAlign: TextAlign.center,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: const InputDecoration(labelText: 'Seconds'),
          ),
        const SizedBox(height: 12),
        Row(
          children: [
            if (widget.showWarmupToggle)
              FilterChip(
                key: const Key('warmup-toggle'),
                label: const Text('Warm-up'),
                selected: _warmup,
                onSelected: widget.locked
                    ? null
                    : (v) => setState(() => _warmup = v),
              ),
            const Spacer(),
            if (!widget.locked)
              FilledButton(
                key: const Key('set-done'),
                onPressed: widget.busy || _weightInvalid ? null : _done,
                child: Text(widget.doneLabel),
              ),
          ],
        ),
      ],
    );
  }
}

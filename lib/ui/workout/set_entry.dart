import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/plates.dart';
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
    this.initialWarmup = false,
    this.doneLabel = 'Done',
    this.plates,
    this.ezBar = false,
    this.trackRpe = true,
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
  final bool initialWarmup;
  final String doneLabel;

  /// When set, a per-side plate line is shown under the weight field. The
  /// bar is the EZ bar when [ezBar], else the barbell.
  final PlateConfig? plates;
  final bool ezBar;

  /// Shows the RPE chips. When false the set keeps its initial RPE.
  final bool trackRpe;

  @override
  State<SetEntry> createState() => SetEntryState();
}

class SetEntryState extends State<SetEntry> {
  late final TextEditingController _weight;
  late final TextEditingController _reps;
  late final TextEditingController _minutes;
  late final TextEditingController _seconds;
  late String _seededWeight;
  late bool _warmup = widget.initialWarmup;
  late double? _rpe = widget.initial.rpe;

  static const _rpeChoices = [6.0, 7.0, 7.5, 8.0, 8.5, 9.0, 9.5, 10.0];

  /// Parses a typed weight, accepting a decimal comma. Null when malformed.
  static double? _parse(String text) =>
      double.tryParse(text.trim().replaceAll(',', '.'));

  bool get _weightInvalid {
    final text = _weight.text.trim();
    return text.isNotEmpty && _parse(text) == null;
  }

  /// Total typed duration, or null when sec is above 59 or the total is 0.
  int? get _timedTotal {
    final m = int.tryParse(_minutes.text.trim()) ?? 0;
    final s = int.tryParse(_seconds.text.trim()) ?? 0;
    if (s > 59 || m * 60 + s <= 0) return null;
    return m * 60 + s;
  }

  bool get _timedInvalid => widget.type == SetType.timed && _timedTotal == null;

  void _stepSeconds(int delta) {
    final m = int.tryParse(_minutes.text.trim()) ?? 0;
    final s = int.tryParse(_seconds.text.trim()) ?? 0;
    final next = (m * 60 + s + delta).clamp(0, 99 * 3600);
    _minutes.text = '${next ~/ 60}';
    _seconds.text = '${next % 60}';
  }

  /// The plate line for the typed weight, or null when it should be hidden.
  String? _plateKey;
  String? _plateText;

  String? get _plateLine {
    final config = widget.plates;
    final v = _parse(_weight.text);
    if (config == null || !_hasWeight || v == null) return null;
    final bar = widget.ezBar ? config.ezBarWeight : config.barWeight;
    // Rebuilds with the same inputs reuse the last answer.
    final key =
        '$v|$bar|${widget.unit.name}|${PlateConfig.encodeInventory(config.inventory)}';
    if (key != _plateKey) {
      _plateKey = key;
      _plateText = plateLine(
        platesFor(
          toKg(v, widget.unit),
          barKg: toKg(bar, widget.unit),
          inventory: config.inventory,
          unit: widget.unit,
        ),
        widget.unit,
      );
    }
    return _plateText;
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
    final initialSeconds = widget.initial.seconds;
    _minutes = TextEditingController(
      text: initialSeconds == null ? '' : '${initialSeconds ~/ 60}',
    )..addListener(() => setState(() {}));
    _seconds = TextEditingController(
      text: initialSeconds == null ? '' : '${initialSeconds % 60}',
    )..addListener(() => setState(() {}));
  }

  @override
  void didUpdateWidget(SetEntry oldWidget) {
    super.didUpdateWidget(oldWidget);
    // A new suggested weight (the previous set was edited) replaces the
    // weight only while the user has not touched the field.
    if (widget.initial.weightKg != oldWidget.initial.weightKg &&
        _weight.text == _seededWeight) {
      final kg = widget.initial.weightKg;
      _seededWeight = kg == null ? '' : _fmt(toDisplay(kg, widget.unit));
      _weight.text = _seededWeight;
    }
  }

  @override
  void dispose() {
    _weight.dispose();
    _reps.dispose();
    _minutes.dispose();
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
    if (_weightInvalid || _timedInvalid) return null;
    final values = widget.type == SetType.timed
        ? SetValues(seconds: _timedTotal, rpe: _rpe)
        : SetValues(
            weightKg: _weightKg(),
            reps: int.tryParse(_reps.text.trim()),
            rpe: _rpe,
          );
    return (values: values, warmup: _warmup);
  }

  void _done() {
    final p = pending;
    if (p != null) widget.onDone(p.values, warmup: p.warmup);
  }

  Widget _rpeRow() => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('RPE', style: Theme.of(context).textTheme.labelMedium),
        Wrap(
          spacing: 6,
          children: [
            ChoiceChip(
              key: const Key('rpe-none'),
              label: const Text('–'),
              selected: _rpe == null,
              onSelected: widget.locked
                  ? null
                  : (_) => setState(() => _rpe = null),
            ),
            for (final v in _rpeChoices)
              ChoiceChip(
                key: Key('rpe-${formatRpe(v)}'),
                label: Text(formatRpe(v)),
                selected: _rpe == v,
                onSelected: widget.locked
                    ? null
                    : (_) => setState(() => _rpe = v),
              ),
          ],
        ),
      ],
    ),
  );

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
        if (_plateLine case final line?)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              line,
              key: const Key('plate-line'),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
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
          Row(
            children: [
              IconButton.filledTonal(
                key: const Key('seconds-minus'),
                tooltip: 'Minus 30 s',
                onPressed: widget.locked ? null : () => _stepSeconds(-30),
                icon: const Icon(Icons.remove),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  key: const Key('minutes-field'),
                  enabled: !widget.locked,
                  controller: _minutes,
                  textAlign: TextAlign.center,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(labelText: 'Min'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  key: const Key('seconds-field'),
                  enabled: !widget.locked,
                  controller: _seconds,
                  textAlign: TextAlign.center,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: InputDecoration(
                    labelText: 'Sec',
                    errorText: (int.tryParse(_seconds.text.trim()) ?? 0) > 59
                        ? '0-59'
                        : null,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filledTonal(
                key: const Key('seconds-plus'),
                tooltip: 'Plus 30 s',
                onPressed: widget.locked ? null : () => _stepSeconds(30),
                icon: const Icon(Icons.add),
              ),
            ],
          ),
        if (widget.trackRpe) _rpeRow(),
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
                onPressed: widget.busy || _weightInvalid || _timedInvalid
                    ? null
                    : _done,
                child: Text(widget.doneLabel),
              ),
          ],
        ),
      ],
    );
  }
}

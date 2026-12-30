import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/plates.dart';
import '../../domain/prefill.dart';
import '../../domain/set_type.dart';
import '../../domain/units.dart';
import '../type.dart';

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

  void _stepReps(int delta) {
    final next = ((int.tryParse(_reps.text.trim()) ?? 0) + delta).clamp(0, 999);
    setState(() => _reps.text = '$next');
  }

  /// A big tabular number you can type into, between − and + steppers.
  Widget _stepper({
    required String keyPrefix,
    required TextEditingController controller,
    required String caption,
    required String minusTip,
    required String plusTip,
    required VoidCallback onMinus,
    required VoidCallback onPlus,
    String? error,
    bool decimal = false,
    Widget? below,
  }) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _StepButton(
          key: Key('$keyPrefix-minus'),
          tooltip: minusTip,
          icon: Icons.remove,
          onPressed: widget.locked ? null : onMinus,
        ),
        Expanded(
          child: Column(
            children: [
              TextField(
                key: Key('$keyPrefix-field'),
                enabled: !widget.locked,
                controller: controller,
                textAlign: TextAlign.center,
                style: numeralStyle(
                  56,
                  color: widget.locked
                      ? theme.colorScheme.onSurface.withValues(alpha: 0.38)
                      : theme.colorScheme.onSurface,
                ),
                keyboardType: TextInputType.numberWithOptions(decimal: decimal),
                inputFormatters: [
                  decimal
                      ? FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))
                      : FilteringTextInputFormatter.digitsOnly,
                ],
                decoration: InputDecoration(
                  isDense: true,
                  contentPadding: const EdgeInsets.only(top: 2, bottom: 4),
                  border: InputBorder.none,
                  hintText: '–',
                  errorText: error,
                ),
              ),
              Text(
                caption,
                style: labelQuiet(theme.textTheme.labelLarge, color: muted),
              ),
              ?below,
            ],
          ),
        ),
        _StepButton(
          key: Key('$keyPrefix-plus'),
          tooltip: plusTip,
          icon: Icons.add,
          onPressed: widget.locked ? null : onPlus,
        ),
      ],
    );
  }

  Widget _rpeRow() {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Row(
        children: [
          SizedBox(
            width: 40,
            child: Text(
              'RPE',
              style: labelQuiet(
                theme.textTheme.labelLarge,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            child: Container(
              height: 44,
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: scheme.surfaceContainer,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  for (final v in <double?>[null, ..._rpeChoices])
                    Expanded(
                      child: RpeSegment(
                        key: Key(
                          v == null ? 'rpe-none' : 'rpe-${formatRpe(v)}',
                        ),
                        label: v == null ? '–' : formatRpe(v),
                        selected: _rpe == v,
                        onTap: widget.locked
                            ? null
                            : () => setState(() => _rpe = v),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final secondsError = (int.tryParse(_seconds.text.trim()) ?? 0) > 59
        ? '0-59'
        : null;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_hasWeight)
          _stepper(
            keyPrefix: 'weight',
            controller: _weight,
            caption: _weightLabel,
            minusTip: 'Decrease weight',
            plusTip: 'Increase weight',
            onMinus: () => _step(-1),
            onPlus: () => _step(1),
            error: _weightInvalid ? 'Not a number' : null,
            decimal: true,
            below: _plateLine == null
                ? null
                : Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      _plateLine!,
                      key: const Key('plate-line'),
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
          ),
        if (_hasReps) ...[
          const SizedBox(height: 20),
          _stepper(
            keyPrefix: 'reps',
            controller: _reps,
            caption: 'Reps',
            minusTip: 'One rep fewer',
            plusTip: 'One rep more',
            onMinus: () => _stepReps(-1),
            onPlus: () => _stepReps(1),
          ),
        ],
        if (widget.type == SetType.timed)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _StepButton(
                key: const Key('seconds-minus'),
                tooltip: 'Minus 30 s',
                icon: Icons.remove,
                onPressed: widget.locked ? null : () => _stepSeconds(-30),
              ),
              Expanded(
                child: _timeField(const Key('minutes-field'), _minutes, 'Min'),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  ':',
                  style: numeralStyle(
                    48,
                    color: widget.locked
                        ? theme.colorScheme.onSurface.withValues(alpha: 0.38)
                        : theme.colorScheme.onSurface,
                  ),
                ),
              ),
              Expanded(
                child: _timeField(
                  const Key('seconds-field'),
                  _seconds,
                  'Sec',
                  error: secondsError,
                ),
              ),
              _StepButton(
                key: const Key('seconds-plus'),
                tooltip: 'Plus 30 s',
                icon: Icons.add,
                onPressed: widget.locked ? null : () => _stepSeconds(30),
              ),
            ],
          ),
        if (widget.trackRpe) _rpeRow(),
        const SizedBox(height: 20),
        Row(
          children: [
            if (widget.showWarmupToggle) ...[
              FilterChip(
                key: const Key('warmup-toggle'),
                label: const Text('Warm-up'),
                selected: _warmup,
                onSelected: widget.locked
                    ? null
                    : (v) => setState(() => _warmup = v),
              ),
              const SizedBox(width: 12),
            ],
            if (!widget.locked)
              Expanded(
                child: FilledButton(
                  key: const Key('set-done'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(64),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                    textStyle: vary(
                      theme.textTheme.titleLarge,
                      weight: 700,
                      width: 110,
                    ),
                  ),
                  onPressed: widget.busy || _weightInvalid || _timedInvalid
                      ? null
                      : _done,
                  child: Text(widget.doneLabel),
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _timeField(
    Key key,
    TextEditingController c,
    String caption, {
    String? error,
  }) {
    final theme = Theme.of(context);
    return Column(
      children: [
        TextField(
          key: key,
          enabled: !widget.locked,
          controller: c,
          textAlign: TextAlign.center,
          style: numeralStyle(
            56,
            color: widget.locked
                ? theme.colorScheme.onSurface.withValues(alpha: 0.38)
                : theme.colorScheme.onSurface,
          ),
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: InputDecoration(
            isDense: true,
            contentPadding: const EdgeInsets.only(top: 2, bottom: 4),
            border: InputBorder.none,
            hintText: '0',
            errorText: error,
          ),
        ),
        Text(
          caption,
          style: labelQuiet(
            theme.textTheme.labelLarge,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

/// A large rounded-square − / + button, easy to hit between sets.
class _StepButton extends StatelessWidget {
  const _StepButton({
    super.key,
    required this.tooltip,
    required this.icon,
    required this.onPressed,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      icon: Icon(icon, size: 28),
      style: IconButton.styleFrom(
        fixedSize: const Size(60, 60),
        backgroundColor: scheme.surfaceContainerHigh,
        foregroundColor: scheme.onSurface,
        disabledBackgroundColor: scheme.surfaceContainer,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
    );
  }
}

/// One cell of the RPE strip: the chosen value fills with the accent.
class RpeSegment extends StatelessWidget {
  const RpeSegment({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final fg = onTap == null
        ? scheme.onSurface.withValues(alpha: 0.38)
        : selected
        ? scheme.onPrimary
        : scheme.onSurface;
    return Semantics(
      button: true,
      selected: selected,
      label: label == '–' ? 'No RPE' : 'RPE $label',
      excludeSemantics: true,
      child: Material(
        color: !selected
            ? Colors.transparent
            : onTap == null
            ? scheme.onSurface.withValues(alpha: 0.12)
            : scheme.primary,
        borderRadius: BorderRadius.circular(11),
        child: InkWell(
          borderRadius: BorderRadius.circular(11),
          onTap: onTap,
          child: Center(
            child: Text(
              label,
              maxLines: 1,
              style: vary(
                theme.textTheme.labelLarge?.copyWith(
                  color: fg,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
                weight: selected ? 760 : 600,
                width: 88,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

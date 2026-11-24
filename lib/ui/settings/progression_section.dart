import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../data/settings_repo.dart';
import '../../domain/units.dart';
import '../workout/workout_providers.dart';

/// Settings rows for progression hints: the switch and the weight step.
class ProgressionSection extends ConsumerWidget {
  const ProgressionSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(progressionSettingsProvider).value;
    final unit = ref.watch(weightUnitProvider).value;
    if (settings == null || unit == null) return const SizedBox.shrink();
    final repo = ref.read(settingsRepoProvider);
    return Column(
      children: [
        SwitchListTile(
          key: const Key('progression-enabled'),
          title: const Text('Progression hints'),
          subtitle: const Text(
            'Suggest a small step up when you hit last time\'s routine target',
          ),
          value: settings.enabled,
          onChanged: (v) =>
              repo.setProgressionSettings(settings.copyWith(enabled: v)),
        ),
        ListTile(
          key: const Key('progression-step'),
          title: const Text('Weight step'),
          trailing: Text(formatWeight(settings.weightStepKg, unit)),
          onTap: () async {
            final kg = await showDialog<double>(
              context: context,
              builder: (_) =>
                  _StepDialog(current: settings.weightStepKg, unit: unit),
            );
            if (kg != null) {
              await repo.setProgressionSettings(
                settings.copyWith(weightStepKg: kg),
              );
            }
          },
        ),
      ],
    );
  }
}

class _StepDialog extends StatefulWidget {
  const _StepDialog({required this.current, required this.unit});

  final double current;
  final WeightUnit unit;

  @override
  State<_StepDialog> createState() => _StepDialogState();
}

class _StepDialogState extends State<_StepDialog> {
  late final TextEditingController _controller;
  String? _error;

  @override
  void initState() {
    super.initState();
    var text = toDisplay(widget.current, widget.unit).toStringAsFixed(2);
    text = text.replaceFirst(RegExp(r'\.?0+$'), '');
    _controller = TextEditingController(text: text);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    final value = double.tryParse(_controller.text.trim().replaceAll(',', '.'));
    final kg = value == null ? null : toKg(value, widget.unit);
    final problem = kg == null
        ? 'Enter a number'
        : ProgressionSettings.validateStepKg(kg);
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    Navigator.of(context).pop(kg);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Weight step'),
    content: TextField(
      key: const Key('progression-step-field'),
      controller: _controller,
      autofocus: true,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: InputDecoration(
        labelText: 'Step (${widget.unit.name})',
        helperText: 'Above 0, at most 20 kg',
        errorText: _error,
      ),
      onSubmitted: (_) => _save(),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Cancel'),
      ),
      FilledButton(onPressed: _save, child: const Text('Save')),
    ],
  );
}

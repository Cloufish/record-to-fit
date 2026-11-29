import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/db.dart';
import '../../data/providers.dart';
import '../../domain/units.dart';
import '../common/labels.dart';
import '../workout/workout_providers.dart';
import 'measurement_chart_screen.dart';
import 'measurement_format.dart';
import 'measurement_providers.dart';
import '../common/insets.dart';

class MeasurementsScreen extends ConsumerWidget {
  const MeasurementsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final types = ref.watch(activeMeasurementTypesProvider).value ?? const [];
    final latest = ref.watch(latestMeasurementsProvider).value ?? const {};
    final unit = ref.watch(weightUnitProvider).value ?? WeightUnit.kg;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Measurements'),
        actions: [
          IconButton(
            tooltip: 'Manage types',
            icon: const Icon(Icons.tune),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const ManageTypesScreen(),
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.add),
        label: const Text('Log measurements'),
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => const LogMeasurementsScreen(),
          ),
        ),
      ),
      body: ListView(
        padding: withBottomInset(context, const EdgeInsets.only(bottom: 88)),
        children: [
          for (final t in types)
            ListTile(
              title: Text(t.name),
              subtitle: Text(
                latest[t.id] == null
                    ? 'No entries yet'
                    : formatDate(latest[t.id]!.takenAt),
              ),
              trailing: latest[t.id] == null
                  ? null
                  : Text(formatMeasurement(t, latest[t.id]!.value, unit)),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => MeasurementChartScreen(typeId: t.id),
                ),
              ),
            ),
          const _BodyFatTile(),
        ],
      ),
    );
  }
}

/// Derived, read-only row for the estimated body fat.
class _BodyFatTile extends ConsumerWidget {
  const _BodyFatTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final series = ref.watch(bodyFatSeriesProvider).value ?? const [];
    final profile = ref.watch(bodyProfileProvider).value;
    final needsProfile = profile?.sex == null || profile?.heightCm == null;
    return ListTile(
      key: const Key('body-fat-tile'),
      title: const Text('Body fat (est.)'),
      subtitle: Text(
        series.isNotEmpty
            ? formatDate(series.last.$1)
            : needsProfile
            ? 'Set up your body profile in Settings'
            : 'Log waist and neck on the same day',
      ),
      trailing: series.isEmpty
          ? null
          : Text('${series.last.$2.toStringAsFixed(1)} %'),
      onTap: series.isEmpty
          ? null
          : () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const BodyFatChartScreen(),
              ),
            ),
    );
  }
}

/// One date, a field per active type (latest value as hint); only the filled
/// fields are saved.
class LogMeasurementsScreen extends ConsumerStatefulWidget {
  const LogMeasurementsScreen({super.key});

  @override
  ConsumerState<LogMeasurementsScreen> createState() =>
      _LogMeasurementsScreenState();
}

class _LogMeasurementsScreenState extends ConsumerState<LogMeasurementsScreen> {
  final _formKey = GlobalKey<FormState>();
  final _controllers = <int, TextEditingController>{};
  DateTime _date = DateTime.now();

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
    );
    if (d != null) setState(() => _date = d);
  }

  Future<void> _save(List<MeasurementType> types, WeightUnit unit) async {
    if (!_formKey.currentState!.validate()) return;
    final repo = ref.read(measurementRepoProvider);
    final values = <int, double>{};
    for (final t in types) {
      final text = _controllers[t.id]?.text.trim() ?? '';
      if (text.isEmpty) continue;
      final v = double.parse(text.replaceAll(',', '.'));
      values[t.id] = measurementToStored(t, v, unit);
    }
    if (values.isNotEmpty) await repo.recordMany(values, _date);
    if (!mounted) return;
    if (values.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Enter at least one value')));
      return;
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final types = ref.watch(activeMeasurementTypesProvider).value;
    final latest = ref.watch(latestMeasurementsProvider).value;
    final unitAsync = ref.watch(weightUnitProvider);
    // Wait for resolved data before building fields (unit/hints).
    if (types == null || latest == null || !unitAsync.hasValue) {
      return Scaffold(
        appBar: AppBar(title: const Text('Log measurements')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    final unit = unitAsync.requireValue;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Log measurements'),
        actions: [
          TextButton(
            onPressed: () => _save(types, unit),
            child: const Text('Save'),
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: withBottomInset(context, const EdgeInsets.all(16)),
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.event),
              title: const Text('Date'),
              trailing: Text(formatDate(_date)),
              onTap: _pickDate,
            ),
            for (final t in types)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: TextFormField(
                  controller: _controllers.putIfAbsent(
                    t.id,
                    TextEditingController.new,
                  ),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: '${t.name} (${measurementUnitLabel(t, unit)})',
                    hintText: latest[t.id] == null
                        ? null
                        : formatNumber(
                            measurementToDisplay(t, latest[t.id]!.value, unit),
                          ),
                    border: const OutlineInputBorder(),
                  ),
                  validator: (s) {
                    final text = (s ?? '').trim();
                    if (text.isEmpty) return null;
                    final v = double.tryParse(text.replaceAll(',', '.'));
                    return v == null || v <= 0
                        ? 'Enter a number above 0'
                        : null;
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class ManageTypesScreen extends ConsumerWidget {
  const ManageTypesScreen({super.key});

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => const _AddTypeDialog(),
    );
    if (name != null && name.isNotEmpty) {
      await ref.read(measurementRepoProvider).addType(name);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final types = ref.watch(allMeasurementTypesProvider).value ?? const [];
    final repo = ref.read(measurementRepoProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Manage types'),
        actions: [
          IconButton(
            tooltip: 'Add type',
            icon: const Icon(Icons.add),
            onPressed: () => _add(context, ref),
          ),
        ],
      ),
      body: ReorderableListView(
        padding: withBottomInset(context, EdgeInsets.zero),
        onReorderItem: (oldIndex, newIndex) {
          final ids = [for (final t in types) t.id];
          ids.insert(newIndex, ids.removeAt(oldIndex));
          repo.reorderTypes(ids);
        },
        children: [
          for (final t in types)
            SwitchListTile(
              key: ValueKey(t.id),
              title: Text(t.name),
              subtitle: Text(t.active ? t.unit : '${t.unit} - hidden'),
              value: t.active,
              onChanged: (v) => repo.setActive(t.id, v),
            ),
        ],
      ),
    );
  }
}

class _AddTypeDialog extends StatefulWidget {
  const _AddTypeDialog();

  @override
  State<_AddTypeDialog> createState() => _AddTypeDialogState();
}

class _AddTypeDialogState extends State<_AddTypeDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Add measurement'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        textCapitalization: TextCapitalization.sentences,
        decoration: const InputDecoration(labelText: 'Name (measured in cm)'),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_controller.text.trim()),
          child: const Text('Add'),
        ),
      ],
    );
  }
}

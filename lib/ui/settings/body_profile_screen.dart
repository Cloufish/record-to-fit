import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/db.dart';
import '../../data/providers.dart';
import '../../domain/body_fat.dart';
import '../progress/measurement_providers.dart';
import '../common/insets.dart';

/// Sex, height and which measurements are waist / hips / neck, for the body
/// fat estimate.
class BodyProfileScreen extends ConsumerStatefulWidget {
  const BodyProfileScreen({super.key});

  @override
  ConsumerState<BodyProfileScreen> createState() => _BodyProfileScreenState();
}

class _BodyProfileScreenState extends ConsumerState<BodyProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _height = TextEditingController();
  Sex? _sex;
  int? _waist, _hips, _neck, _bodyFat;
  bool _loaded = false;

  @override
  void dispose() {
    _height.dispose();
    super.dispose();
  }

  static String? _validateHeight(String? s) {
    final text = (s ?? '').trim();
    if (text.isEmpty) return null;
    final v = double.tryParse(text.replaceAll(',', '.'));
    return v == null || v < 100 || v > 250 ? 'Enter 100-250 cm' : null;
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final text = _height.text.trim().replaceAll(',', '.');
    final repo = ref.read(settingsRepoProvider);
    await repo.setBodyProfile(
      sex: _sex,
      heightCm: text.isEmpty ? null : double.parse(text),
    );
    await repo.setMeasurementRoles(
      MeasurementRoles(
        waist: _waist,
        hips: _hips,
        neck: _neck,
        bodyFat: _bodyFat,
      ),
    );
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(bodyProfileProvider);
    final roles = ref.watch(measurementRolesProvider);
    final types = ref.watch(allMeasurementTypesProvider).value;
    if (!profile.hasValue || !roles.hasValue || types == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Body profile')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    if (!_loaded) {
      _loaded = true;
      final p = profile.requireValue;
      final r = roles.requireValue;
      _sex = p.sex;
      _height.text = p.heightCm == null ? '' : '${p.heightCm}';
      _waist = r.waist;
      _hips = r.hips;
      _neck = r.neck;
      _bodyFat = r.bodyFat;
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text('Body profile'),
        actions: [TextButton(onPressed: _save, child: const Text('Save'))],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: withBottomInset(context, const EdgeInsets.all(16)),
          children: [
            const Text(
              'Body fat uses your entered body fat %, else an estimate (US Navy '
              'method) from your waist, '
              'neck and, for women, hip measurements, else your waist size.',
            ),
            const SizedBox(height: 16),
            SegmentedButton<Sex>(
              emptySelectionAllowed: true,
              segments: const [
                ButtonSegment(value: Sex.male, label: Text('Male')),
                ButtonSegment(value: Sex.female, label: Text('Female')),
              ],
              selected: {?_sex},
              onSelectionChanged: (s) =>
                  setState(() => _sex = s.isEmpty ? null : s.first),
            ),
            const SizedBox(height: 16),
            TextFormField(
              key: const Key('height-field'),
              controller: _height,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Height (cm)',
                border: OutlineInputBorder(),
              ),
              validator: _validateHeight,
            ),
            const SizedBox(height: 24),
            Text(
              'Which measurement is which',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 8),
            _rolePicker(
              const Key('role-waist'),
              'Waist',
              types,
              _waist,
              (v) => _waist = v,
            ),
            _rolePicker(
              const Key('role-hips'),
              'Hips (women only)',
              types,
              _hips,
              (v) => _hips = v,
            ),
            _rolePicker(
              const Key('role-neck'),
              'Neck',
              types,
              _neck,
              (v) => _neck = v,
            ),
            _rolePicker(
              const Key('role-bodyfat'),
              'Body fat %',
              types,
              _bodyFat,
              (v) => _bodyFat = v,
            ),
          ],
        ),
      ),
    );
  }

  Widget _rolePicker(
    Key key,
    String label,
    List<MeasurementType> types,
    int? value,
    void Function(int?) onChanged,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: DropdownButtonFormField<int>(
        key: key,
        initialValue: types.any((t) => t.id == value) ? value : null,
        isExpanded: true,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
        ),
        items: [
          for (final t in types)
            DropdownMenuItem<int>(value: t.id, child: Text(t.name)),
        ],
        onChanged: (v) => setState(() => onChanged(v)),
      ),
    );
  }
}

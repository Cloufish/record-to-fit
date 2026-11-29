import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../data/providers.dart';
import '../../domain/muscles.dart';
import '../../domain/set_type.dart';
import '../common/labels.dart';
import '../common/insets.dart';

class CustomExerciseForm extends ConsumerStatefulWidget {
  const CustomExerciseForm({super.key});

  @override
  ConsumerState<CustomExerciseForm> createState() => _CustomExerciseFormState();
}

class _CustomExerciseFormState extends ConsumerState<CustomExerciseForm> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _primary = <Muscle>{};
  final _secondary = <Muscle>{};
  String? _equipment;
  SetType _setType = SetType.weightReps;
  String? _photoPath;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    final x = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (x != null) setState(() => _photoPath = x.path);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await ref
          .read(exerciseRepoProvider)
          .createCustom(
            name: _name.text.trim(),
            primary: _primary.toList(),
            secondary: _secondary.toList(),
            equipment: _equipment,
            setType: _setType,
            photoPath: _photoPath,
          );
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text("Couldn't save the exercise: $e")));
      return;
    }
    if (mounted) Navigator.of(context).pop();
  }

  Widget _muscleChips(Set<Muscle> selected, Set<Muscle> exclude) => Wrap(
    spacing: 8,
    children: [
      for (final m in Muscle.values)
        FilterChip(
          label: Text(muscleLabel(m)),
          selected: selected.contains(m),
          onSelected: exclude.contains(m)
              ? null
              : (on) =>
                    setState(() => on ? selected.add(m) : selected.remove(m)),
        ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('New exercise'),
        actions: [
          TextButton(
            onPressed: _saving ? null : _save,
            child: const Text('Save'),
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: withBottomInset(context, const EdgeInsets.all(16)),
          children: [
            TextFormField(
              controller: _name,
              decoration: const InputDecoration(
                labelText: 'Name',
                border: OutlineInputBorder(),
              ),
              textCapitalization: TextCapitalization.sentences,
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Enter a name' : null,
            ),
            const SizedBox(height: 16),
            Text('Primary muscles', style: theme.textTheme.titleMedium),
            FormField<Set<Muscle>>(
              validator: (_) =>
                  _primary.isEmpty ? 'Pick at least one primary muscle' : null,
              builder: (state) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _muscleChips(_primary, _secondary),
                  if (state.hasError)
                    Text(
                      state.errorText!,
                      style: TextStyle(color: theme.colorScheme.error),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text('Secondary muscles', style: theme.textTheme.titleMedium),
            _muscleChips(_secondary, _primary),
            const SizedBox(height: 16),
            DropdownButtonFormField<String?>(
              initialValue: _equipment,
              decoration: const InputDecoration(
                labelText: 'Equipment',
                border: OutlineInputBorder(),
              ),
              items: [
                const DropdownMenuItem(value: null, child: Text('Other')),
                for (final e in equipmentOptions.where((e) => e != 'other'))
                  DropdownMenuItem(value: e, child: Text(capitalize(e))),
              ],
              onChanged: (v) => _equipment = v,
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<SetType>(
              initialValue: _setType,
              decoration: const InputDecoration(
                labelText: 'Set type',
                border: OutlineInputBorder(),
              ),
              items: [
                for (final t in SetType.values)
                  DropdownMenuItem(value: t, child: Text(setTypeLabel(t))),
              ],
              onChanged: (v) => _setType = v ?? _setType,
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: _pickPhoto,
              icon: const Icon(Icons.photo),
              label: Text(
                _photoPath == null ? 'Add photo (optional)' : 'Change photo',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

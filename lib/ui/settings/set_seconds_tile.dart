import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../data/settings_repo.dart';

/// Settings row for the assumed time per rep-based set (routine estimates).
class SetSecondsTile extends ConsumerWidget {
  const SetSecondsTile({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final seconds =
        ref.watch(setSecondsProvider).value ?? SettingsRepo.defaultSetSeconds;
    return ListTile(
      key: const Key('set-seconds'),
      leading: const Icon(Icons.timer_outlined),
      title: const Text('Time per set'),
      subtitle: const Text('Used for the estimated routine duration'),
      trailing: Text('$seconds s'),
      onTap: () async {
        final repo = ref.read(settingsRepoProvider);
        final value = await showDialog<int>(
          context: context,
          builder: (_) => _SetSecondsDialog(current: seconds),
        );
        if (value != null) await repo.setSetSeconds(value);
      },
    );
  }
}

class _SetSecondsDialog extends StatefulWidget {
  const _SetSecondsDialog({required this.current});

  final int current;

  @override
  State<_SetSecondsDialog> createState() => _SetSecondsDialogState();
}

class _SetSecondsDialogState extends State<_SetSecondsDialog> {
  late final _ctrl = TextEditingController(text: '${widget.current}');
  String? _error;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _save() {
    final n = int.tryParse(_ctrl.text.trim());
    if (n == null ||
        n < SettingsRepo.minSetSeconds ||
        n > SettingsRepo.maxSetSeconds) {
      setState(() => _error = 'Enter 5-300');
      return;
    }
    Navigator.of(context).pop(n);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Time per set'),
    content: TextField(
      key: const Key('set-seconds-field'),
      controller: _ctrl,
      keyboardType: TextInputType.number,
      decoration: InputDecoration(labelText: 'Seconds', errorText: _error),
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

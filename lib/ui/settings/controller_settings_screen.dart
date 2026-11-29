import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../domain/controller_actions.dart';
import '../workout/controller_input.dart';
import '../common/insets.dart';

String keyLabel(int keyId) {
  final key = LogicalKeyboardKey.findKeyByKeyId(keyId);
  final label = key?.keyLabel ?? '';
  if (label.isNotEmpty) return label;
  return key?.debugName ?? 'Key 0x${keyId.toRadixString(16)}';
}

/// Lets the user pick which controller button does what.
class ControllerSettingsScreen extends ConsumerWidget {
  const ControllerSettingsScreen({super.key});

  Future<void> _learn(
    BuildContext context,
    WidgetRef ref,
    ControllerAction action,
    ControllerMapping current,
  ) async {
    final keyId = await showDialog<int>(
      context: context,
      builder: (_) => _LearnDialog(action: action),
    );
    if (keyId == null) return;
    await ref
        .read(settingsRepoProvider)
        .setControllerMapping(current.assign(action, keyId));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mapping = ref.watch(controllerMappingProvider).value;
    return Scaffold(
      appBar: AppBar(title: const Text('Controller buttons')),
      body: mapping == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: withBottomInset(context, EdgeInsets.zero),
              children: [
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                    'Tap an action, then press the button you want to use. '
                    'Works with controllers that act as a keyboard or gamepad.',
                  ),
                ),
                for (final a in ControllerAction.values)
                  ListTile(
                    title: Text(a.label),
                    subtitle: Text(
                      mapping.keys[a] == null
                          ? 'Not set'
                          : keyLabel(mapping.keys[a]!),
                    ),
                    onTap: () => _learn(context, ref, a, mapping),
                    trailing: mapping.keys[a] == null
                        ? null
                        : IconButton(
                            key: Key('clear-${a.name}'),
                            tooltip: 'Clear',
                            icon: const Icon(Icons.close),
                            onPressed: () => ref
                                .read(settingsRepoProvider)
                                .setControllerMapping(mapping.clear(a)),
                          ),
                  ),
              ],
            ),
    );
  }
}

class _LearnDialog extends StatefulWidget {
  const _LearnDialog({required this.action});

  final ControllerAction action;

  @override
  State<_LearnDialog> createState() => _LearnDialogState();
}

class _LearnDialogState extends State<_LearnDialog> {
  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_onKey);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    super.dispose();
  }

  bool _onKey(KeyEvent event) {
    if (event is! KeyDownEvent) return false;
    HardwareKeyboard.instance.removeHandler(_onKey);
    Navigator.of(context).pop(event.logicalKey.keyId);
    return true;
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.action.label),
    content: const Text('Press a button on your controller…'),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Cancel'),
      ),
    ],
  );
}

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../domain/plates.dart';
import '../workout/workout_providers.dart';

/// Settings rows for the plate calculator: bar weights and plate stock, all
/// in the current weight unit.
class PlateCalculatorSection extends ConsumerWidget {
  const PlateCalculatorSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final config = ref.watch(plateConfigProvider).value;
    final unit = ref.watch(weightUnitProvider).value;
    if (config == null || unit == null) return const SizedBox.shrink();
    final repo = ref.read(settingsRepoProvider);
    Future<void> save(PlateConfig c) => repo.setPlateConfig(unit, c);

    Future<void> askNumber(
      String title,
      String suffix,
      double? current,
      void Function(double) onValue,
    ) async {
      final v = await showDialog<double>(
        context: context,
        builder: (_) => _NumberDialog(
          title: title,
          label: '$title ($suffix)',
          current: current,
        ),
      );
      if (v != null) onValue(v);
    }

    final sizes = config.inventory.keys.toList()
      ..sort((a, b) => b.compareTo(a));
    return Column(
      children: [
        ListTile(
          key: const Key('plate-bar'),
          title: const Text('Bar weight'),
          trailing: Text('${formatPlate(config.barWeight)} ${unit.name}'),
          onTap: () => askNumber(
            'Bar weight',
            unit.name,
            config.barWeight,
            (v) => save(config.copyWith(barWeight: v)),
          ),
        ),
        ListTile(
          key: const Key('plate-ez-bar'),
          title: const Text('EZ bar weight'),
          trailing: Text('${formatPlate(config.ezBarWeight)} ${unit.name}'),
          onTap: () => askNumber(
            'EZ bar weight',
            unit.name,
            config.ezBarWeight,
            (v) => save(config.copyWith(ezBarWeight: v)),
          ),
        ),
        for (final size in sizes)
          ListTile(
            key: Key('plate-row-${formatPlate(size)}'),
            title: Text('${formatPlate(size)} ${unit.name} plates'),
            subtitle: Text('${config.inventory[size]} pairs'),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  key: Key('plate-minus-${formatPlate(size)}'),
                  tooltip: 'Fewer pairs',
                  icon: const Icon(Icons.remove),
                  onPressed: () {
                    final next = Map.of(config.inventory);
                    final n = next[size]! - 1;
                    if (n < 1) {
                      next.remove(size);
                    } else {
                      next[size] = n;
                    }
                    save(config.copyWith(inventory: next));
                  },
                ),
                IconButton(
                  key: Key('plate-plus-${formatPlate(size)}'),
                  tooltip: 'More pairs',
                  icon: const Icon(Icons.add),
                  onPressed: config.inventory[size]! >= PlateConfig.maxPairs
                      ? null
                      : () => save(
                          config.copyWith(
                            inventory: {
                              ...config.inventory,
                              size: config.inventory[size]! + 1,
                            },
                          ),
                        ),
                ),
                IconButton(
                  key: Key('plate-remove-${formatPlate(size)}'),
                  tooltip: 'Remove plate size',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => save(
                    config.copyWith(
                      inventory: Map.of(config.inventory)..remove(size),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ListTile(
          key: const Key('plate-add'),
          leading: const Icon(Icons.add),
          title: const Text('Add plate size'),
          subtitle: sizes.length >= PlateConfig.maxSizes
              ? const Text(
                  'At most '
                  '${PlateConfig.maxSizes} sizes',
                )
              : null,
          enabled: sizes.length < PlateConfig.maxSizes,
          onTap: () => askNumber(
            'Plate size',
            unit.name,
            null,
            (v) => save(
              config.copyWith(
                inventory: {...config.inventory, v: config.inventory[v] ?? 1},
              ),
            ),
          ),
        ),
        ListTile(
          key: const Key('plate-reset'),
          leading: const Icon(Icons.restart_alt),
          title: const Text('Reset to defaults'),
          onTap: () => save(PlateConfig.defaults(unit)),
        ),
      ],
    );
  }
}

class _NumberDialog extends StatefulWidget {
  const _NumberDialog({required this.title, required this.label, this.current});

  final String title;
  final String label;
  final double? current;

  @override
  State<_NumberDialog> createState() => _NumberDialogState();
}

class _NumberDialogState extends State<_NumberDialog> {
  late final _ctrl = TextEditingController(
    text: widget.current == null ? '' : formatPlate(widget.current!),
  );
  String? _error;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _save() {
    final v = double.tryParse(_ctrl.text.trim().replaceAll(',', '.'));
    if (v == null ||
        !v.isFinite ||
        v < PlateConfig.minPlate ||
        v > PlateConfig.maxWeight) {
      setState(
        () => _error =
            'Enter a number from ${PlateConfig.minPlate} to ${PlateConfig.maxWeight.toInt()}',
      );
      return;
    }
    Navigator.of(context).pop(v);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: TextField(
      key: const Key('plate-number-field'),
      controller: _ctrl,
      autofocus: true,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: InputDecoration(labelText: widget.label, errorText: _error),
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

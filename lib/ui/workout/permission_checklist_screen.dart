import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../platform/permissions.dart';
import '../common/insets.dart';

String _label(PermissionItem item) => switch (item) {
  PermissionItem.notifications => 'Notifications',
  PermissionItem.exactAlarm => 'Exact alarms',
  PermissionItem.batteryOptimization => 'Battery optimisation',
  PermissionItem.colorOsBackground => 'ColorOS background activity',
};

String _hint(PermissionItem item) => switch (item) {
  PermissionItem.notifications => 'Needed to show the rest alarm.',
  PermissionItem.exactAlarm => 'Lets the alarm fire exactly on time.',
  PermissionItem.batteryOptimization =>
    'Stops the system from delaying the alarm. In the list that opens, show '
        "all apps, find Record to Fit and choose Don't optimise.",
  PermissionItem.colorOsBackground => colorOsInstructions,
};

/// Checklist of everything the rest alarm needs. Pops with `true` once all
/// items are granted and the owner taps Continue.
class PermissionChecklistScreen extends ConsumerStatefulWidget {
  const PermissionChecklistScreen({super.key});

  @override
  ConsumerState<PermissionChecklistScreen> createState() => _State();
}

class _State extends ConsumerState<PermissionChecklistScreen>
    with WidgetsBindingObserver {
  Map<PermissionItem, bool>? _state;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Settings pages are left via the system UI; re-check on return.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh() async {
    final s = await ref.read(permissionCheckerProvider).checkAll();
    if (mounted) setState(() => _state = s);
  }

  Future<void> _fix(PermissionItem item) async {
    await ref.read(permissionCheckerProvider).request(item);
    if (!mounted) return;
    await _refresh();
  }

  Future<void> _ack() async {
    await ref.read(permissionCheckerProvider).acknowledgeColorOs();
    if (!mounted) return;
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final state = _state;
    return Scaffold(
      appBar: AppBar(title: const Text('Before you start')),
      body: state == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: withBottomInset(context, EdgeInsets.zero),
              children: [
                for (final item in PermissionItem.values)
                  _row(context, item, state[item] ?? false),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: FilledButton(
                    onPressed: allRequiredGranted(state)
                        ? () => Navigator.of(context).maybePop(true)
                        : null,
                    child: const Text('Continue'),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _row(BuildContext context, PermissionItem item, bool ok) {
    final scheme = Theme.of(context).colorScheme;
    final isColorOs = item == PermissionItem.colorOsBackground;
    return ListTile(
      leading: Icon(
        ok ? Icons.check_circle : Icons.error_outline,
        color: ok ? scheme.primary : scheme.error,
      ),
      title: Text(_label(item)),
      subtitle: Text(_hint(item)),
      trailing: ok
          ? null
          : Wrap(
              spacing: 8,
              children: [
                OutlinedButton(
                  onPressed: () => _fix(item),
                  child: const Text('Fix'),
                ),
                if (isColorOs)
                  FilledButton(
                    onPressed: _ack,
                    child: const Text("I've done this"),
                  ),
              ],
            ),
    );
  }
}

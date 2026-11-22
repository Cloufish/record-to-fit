import 'package:material_ui/material_ui.dart';

/// Rebuilds everything below it from scratch (fresh provider state). Used
/// after a backup import so every screen shows the restored data.
class AppRestart extends StatefulWidget {
  const AppRestart({super.key, required this.child});

  final Widget child;

  static void restart(BuildContext context) =>
      context.findAncestorStateOfType<_AppRestartState>()?._restart();

  @override
  State<AppRestart> createState() => _AppRestartState();
}

class _AppRestartState extends State<AppRestart> {
  int _generation = 0;

  void _restart() => setState(() => _generation++);

  @override
  Widget build(BuildContext context) =>
      KeyedSubtree(key: ValueKey(_generation), child: widget.child);
}

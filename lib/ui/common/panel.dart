import 'package:material_ui/material_ui.dart';

/// The app's grouped surface: a quiet fill, a hairline edge and 18 radius.
/// Ink from tiles inside stays within the rounded corners.
class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.padding});

  final Widget child;
  final EdgeInsetsGeometry? padding;

  static BoxDecoration decoration(ColorScheme scheme) => BoxDecoration(
    color: scheme.surfaceContainerLow,
    borderRadius: BorderRadius.circular(18),
    border: Border.all(color: scheme.outlineVariant),
  );

  @override
  Widget build(BuildContext context) => Container(
    clipBehavior: Clip.antiAlias,
    decoration: decoration(Theme.of(context).colorScheme),
    padding: padding,
    child: Material(type: MaterialType.transparency, child: child),
  );
}

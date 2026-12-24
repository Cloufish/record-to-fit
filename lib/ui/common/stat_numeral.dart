import 'package:material_ui/material_ui.dart';

import '../type.dart';

/// A big numeral with its unit beneath: "52" over "min".
class StatNumeral extends StatelessWidget {
  const StatNumeral({
    super.key,
    required this.value,
    required this.unit,
    this.size = 44,
  });

  final String value;
  final String unit;
  final double size;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            style: numeralStyle(size, color: theme.colorScheme.onSurface),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          unit,
          style: labelQuiet(
            theme.textTheme.labelLarge,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

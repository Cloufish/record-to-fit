import 'package:material_ui/material_ui.dart';

import '../../domain/routine_colors.dart';

/// Small filled circle in a routine's colour.
class RoutineColorDot extends StatelessWidget {
  const RoutineColorDot({super.key, required this.color, this.size = 10});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
  );
}

/// The palette as a row of tappable swatches; [selected] gets a ring.
class ColorSwatchRow extends StatelessWidget {
  const ColorSwatchRow({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  final int selected;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final ring = Theme.of(context).colorScheme.onSurface;
    return Wrap(
      spacing: 10,
      runSpacing: 8,
      children: [
        for (var i = 0; i < routineColors.length; i++)
          Semantics(
            button: true,
            selected: i == selected,
            label: 'Colour ${i + 1}',
            child: InkResponse(
              key: Key('swatch-$i'),
              onTap: () => onChanged(i),
              radius: 22,
              child: Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: routineColors[i],
                  shape: BoxShape.circle,
                  border: i == selected
                      ? Border.all(color: ring, width: 3)
                      : null,
                ),
                child: i == selected
                    ? const Icon(Icons.check, size: 18, color: Colors.white)
                    : null,
              ),
            ),
          ),
      ],
    );
  }
}

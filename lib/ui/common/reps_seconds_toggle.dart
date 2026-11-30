import 'package:material_ui/material_ui.dart';

import '../../domain/routine_set_type.dart';
import '../../domain/set_type.dart';

/// "Reps | Seconds" switch for one exercise. [value] is the current type and
/// [exerciseType] the exercise's own, which decides what "Reps" means.
class RepsSecondsToggle extends StatelessWidget {
  const RepsSecondsToggle({
    super.key,
    required this.exerciseType,
    required this.value,
    required this.onChanged,
    this.enabled = true,
  });

  final SetType exerciseType;
  final SetType value;
  final ValueChanged<SetType> onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final reps = repsTypeFor(exerciseType);
    return SegmentedButton<SetType>(
      showSelectedIcon: false,
      segments: [
        ButtonSegment(value: reps, label: const Text('Reps')),
        const ButtonSegment(value: SetType.timed, label: Text('Seconds')),
      ],
      selected: {value == SetType.timed ? SetType.timed : reps},
      onSelectionChanged: enabled ? (s) => onChanged(s.single) : null,
    );
  }
}

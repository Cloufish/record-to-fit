import 'package:material_ui/material_ui.dart';

import '../../domain/muscles.dart';
import '../../domain/volume.dart';

/// "2.5 sets", "12 sets", "1 set" - at most one decimal.
String formatSets(double v) {
  var t = v.toStringAsFixed(1);
  if (t.endsWith('.0')) t = t.substring(0, t.length - 2);
  return t == '1' ? '1 set' : '$t sets';
}

String _suffix(VolumeStatus s) => switch (s) {
  VolumeStatus.ok => ' ✓',
  VolumeStatus.low => ' ⚠ low',
  VolumeStatus.missing => ' ⚠ missing',
  VolumeStatus.notTracked => '',
};

/// One bar per muscle group (all of them), scaled to max(threshold, value)
/// across groups so a bar at its threshold reads full.
class VolumePanel extends StatelessWidget {
  const VolumePanel({super.key, required this.sets, required this.thresholds});

  final Map<MuscleGroup, double> sets;
  final Map<MuscleGroup, int?> thresholds;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    var maxV = 1.0;
    for (final g in MuscleGroup.values) {
      final v = sets[g] ?? 0;
      final t = (thresholds[g] ?? 0).toDouble();
      if (v > maxV) maxV = v;
      if (t > maxV) maxV = t;
    }
    return Column(
      children: [
        for (final g in MuscleGroup.values)
          _row(scheme, g, sets[g] ?? 0, thresholds[g], maxV),
      ],
    );
  }

  Widget _row(
    ColorScheme scheme,
    MuscleGroup g,
    double v,
    int? threshold,
    double maxV,
  ) {
    final status = statusFor(v, threshold);
    final muted = status == VolumeStatus.notTracked;
    final warn = status == VolumeStatus.low || status == VolumeStatus.missing;
    final color = muted
        ? scheme.outline
        : warn
        ? scheme.error
        : scheme.primary;
    final textColor = muted ? scheme.outline : (warn ? scheme.error : null);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Row(
        children: [
          SizedBox(
            width: 88,
            child: Text(g.label, style: TextStyle(color: textColor)),
          ),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: (v / maxV).clamp(0.0, 1.0),
                minHeight: 10,
                color: color,
                backgroundColor: scheme.surfaceContainerHighest,
              ),
            ),
          ),
          const SizedBox(width: 12),
          SizedBox(
            width: 120,
            child: Text(
              '${formatSets(v)}${_suffix(status)}',
              textAlign: TextAlign.end,
              style: TextStyle(color: textColor),
            ),
          ),
        ],
      ),
    );
  }
}

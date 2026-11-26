// One-off generator: classifies exercises as warm-up / cool-down by name and
// category and writes assets/exercises/routine_phase.json. The output is then
// hand-checked and committed; do not re-run over a hand-edited file.
// Run with `dart run tool/gen_routine_phase.dart`.
import 'dart:convert';
import 'dart:io';

const _warmupWords = [
  'circles',
  'swing',
  'rotation',
  'jumping jack',
  'high knee',
  'march',
  'skip',
  'dynamic',
  'walk',
  'jog',
  'butt kick',
  'inchworm',
  "world's greatest",
];

// Hand-check results: dynamic moves the rule filed under cool-down.
const _dynamicNames = {
  'crossover reverse lunge',
  'frog hops',
  'front leg raises',
  'rear leg raises',
  'side leg raises',
  'scissor kick',
  'sit squats',
  'split squats',
  'windmills',
  'groiners',
  'iron crosses (stretch)',
  'round the world shoulder stretch',
};
// Hand-check results: neither a warm-up nor a cool-down.
const _noPhaseNames = {
  'box skip',
  'sledgehammer swings',
  'vertical swing',
  'stomach vacuum',
  'superman',
  'shoulder raise',
};

void main() {
  final list = jsonDecode(
    File('assets/exercises/exercises.json').readAsStringSync(),
  ) as List;
  final out = <String, List<String>>{};
  for (final raw in list) {
    final e = raw as Map<String, dynamic>;
    final id = e['id'] as String;
    final name = (e['name'] as String).toLowerCase();
    final category = e['category'] as String;
    final equipment = e['equipment'] as String?;
    final phases = <String>{};
    if (category == 'cardio') phases.add('warmup');
    final dynamicMove = _warmupWords.any(name.contains);
    if (category == 'stretching') {
      if (dynamicMove) {
        phases.add('warmup');
      } else {
        phases.add('cooldown');
      }
      // Static stretches that also work as an easy pre-session move stay
      // cool-down only; dynamic ones are warm-up only.
    } else if (dynamicMove &&
        (category == 'plyometrics' || category == 'cardio')) {
      phases.add('warmup');
    }
    if (name.contains('smr') ||
        name.contains('foam roll') ||
        equipment == 'foam roll') {
      phases.add('cooldown');
    }
    if (_dynamicNames.contains(name)) {
      phases
        ..remove('cooldown')
        ..add('warmup');
    }
    if (_noPhaseNames.contains(name)) phases.clear();
    if (phases.isNotEmpty) out[id] = (phases.toList()..sort());
  }
  const enc = JsonEncoder.withIndent(' ');
  File('assets/exercises/routine_phase.json')
      .writeAsStringSync(enc.convert(out));
  final warm = out.values.where((v) => v.contains('warmup')).length;
  final cool = out.values.where((v) => v.contains('cooldown')).length;
  stdout.writeln('tagged ${out.length}: warmup $warm, cooldown $cool');
}

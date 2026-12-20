import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/domain/yaml_writer.dart';
import 'package:yaml/yaml.dart';

void main() {
  test('round-trips nested maps, lists, flow maps and tricky strings', () {
    final text = toYaml({
      'name': 'Push: day #1',
      'plain': 'Bench Press',
      'reserved': 'yes',
      'date': '2026-12-01',
      'quote': 'He said "go"\nnow',
      'n': 3,
      'x': 2.5,
      'whole': 60.0,
      'skipped': null,
      'empty': <Object>[],
      'list': [
        {'a': 1, 'b': 'two', 'none': null},
        'scalar',
        YamlFlow({'w': 60.0, 'r': 8, 'rpe': null}),
      ],
      'nested': {
        'inner': ['x', 'y'],
      },
    });
    final parsed = loadYaml(text) as YamlMap;
    expect(parsed['name'], 'Push: day #1');
    expect(parsed['plain'], 'Bench Press');
    expect(parsed['reserved'], 'yes');
    expect(parsed['date'], '2026-12-01');
    expect(parsed['quote'], 'He said "go"\nnow');
    expect(parsed['n'], 3);
    expect(parsed['x'], 2.5);
    expect(parsed['whole'], 60);
    expect(parsed.containsKey('skipped'), isFalse);
    expect(parsed.containsKey('empty'), isFalse);
    final list = parsed['list'] as YamlList;
    expect(Map.of(list[0] as YamlMap), {'a': 1, 'b': 'two'});
    expect(list[1], 'scalar');
    expect(Map.of(list[2] as YamlMap), {'w': 60, 'r': 8});
    expect(text, contains('{w: 60, r: 8}'));
    expect(List.of((parsed['nested'] as YamlMap)['inner'] as YamlList), [
      'x',
      'y',
    ]);
  });
}

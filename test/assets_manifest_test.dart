import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every exercise image directory is declared in pubspec.yaml', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final declared = RegExp(r'^\s*-\s*(assets/exercises/img/[^\s]+)\s*$',
            multiLine: true)
        .allMatches(pubspec)
        .map((m) => m.group(1)!)
        .toSet();
    final missing = <String>[];
    for (final d in Directory('assets/exercises/img').listSync()) {
      if (d is! Directory) continue;
      final name = d.uri.pathSegments.lastWhere((s) => s.isNotEmpty);
      if (!declared.contains('assets/exercises/img/$name/')) {
        missing.add(name);
      }
    }
    expect(missing, isEmpty,
        reason: 'add these to flutter: assets: in pubspec.yaml');
  });

  test('every image ref in exercises.json points to an existing file', () {
    final list = jsonDecode(
      File('assets/exercises/exercises.json').readAsStringSync(),
    ) as List;
    final missing = <String>[];
    for (final e in list) {
      for (final ref in (e as Map)['images'] as List) {
        final s = ref as String;
        expect(s, startsWith('asset:'));
        final path = s.substring(6);
        if (!File(path).existsSync()) missing.add(path);
      }
    }
    expect(missing, isEmpty);
  });
}

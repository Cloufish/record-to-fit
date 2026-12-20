import 'dart:convert';

/// Wraps a map of scalars so it is written on one line: `{a: 1, b: 2}`.
class YamlFlow {
  const YamlFlow(this.map);
  final Map<String, Object?> map;
}

/// Writes maps, lists, [YamlFlow], strings, numbers, bools and null as
/// block-style YAML. Null map entries and empty lists/maps are left out.
String toYaml(Map<String, Object?> root) {
  final out = StringBuffer();
  _writeMap(out, root, 0);
  return out.toString();
}

bool _skip(Object? v) =>
    v == null ||
    (v is List && v.isEmpty) ||
    (v is Map && v.isEmpty) ||
    (v is YamlFlow && v.map.values.every((x) => x == null));

bool _isBlock(Object? v) => v is Map || v is List;

void _writeMap(StringBuffer out, Map<String, Object?> m, int indent) {
  final pad = ' ' * indent;
  for (final e in m.entries) {
    if (_skip(e.value)) continue;
    final key = _scalar(e.key);
    if (e.value is Map) {
      out.writeln('$pad$key:');
      _writeMap(out, (e.value as Map).cast<String, Object?>(), indent + 2);
    } else if (e.value is List) {
      out.writeln('$pad$key:');
      _writeList(out, e.value as List, indent + 2);
    } else {
      out.writeln('$pad$key: ${_inline(e.value)}');
    }
  }
}

void _writeList(StringBuffer out, List l, int indent) {
  final pad = ' ' * indent;
  for (final v in l) {
    if (v is Map) {
      final m = {
        for (final e in v.cast<String, Object?>().entries)
          if (!_skip(e.value)) e.key: e.value,
      };
      if (m.isEmpty) {
        out.writeln('$pad- {}');
        continue;
      }
      // First entry shares the dash line; the rest align under it.
      final buf = StringBuffer();
      _writeMap(buf, m, indent + 2);
      out.write('$pad- ${buf.toString().substring(indent + 2)}');
    } else if (v is List) {
      out.writeln('$pad-');
      _writeList(out, v, indent + 2);
    } else {
      out.writeln('$pad- ${_inline(v)}');
    }
  }
}

String _inline(Object? v) {
  if (v is YamlFlow) {
    final parts = [
      for (final e in v.map.entries)
        if (e.value != null && !_isBlock(e.value))
          '${_scalar(e.key)}: ${_scalar(e.value)}',
    ];
    return '{${parts.join(', ')}}';
  }
  return _scalar(v);
}

final _plain = RegExp(r"^[A-Za-z][A-Za-z0-9 _./()'+-]*$");
const _reserved = {
  'true',
  'false',
  'yes',
  'no',
  'on',
  'off',
  'null',
  'y',
  'n',
  '~',
};

String _scalar(Object? v) {
  if (v == null) return 'null';
  if (v is bool || v is int) return '$v';
  if (v is double) {
    if (v == v.roundToDouble()) return v.toStringAsFixed(0);
    return double.parse(v.toStringAsFixed(2)).toString();
  }
  final s = '$v';
  final safe =
      _plain.hasMatch(s) &&
      !s.endsWith(' ') &&
      !_reserved.contains(s.toLowerCase());
  // JSON strings are valid YAML double-quoted scalars.
  return safe ? s : jsonEncode(s);
}

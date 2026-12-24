import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/db.dart';
import '../../data/providers.dart';
import '../../data/routine_import_repo.dart';
import '../../data/routine_repo.dart';
import '../../domain/duration_format.dart';
import '../../domain/routine_import.dart';
import '../../domain/set_type.dart';

/// Copies the prompt that teaches Claude the routine file format.
Future<void> copyClaudeInstructions(BuildContext context, WidgetRef ref) async {
  final messenger = ScaffoldMessenger.of(context);
  final db = ref.read(databaseProvider);
  final names = [
    for (final e in await (db.select(
      db.exercises,
    )..where((e) => e.archived.equals(false))).get())
      e.name,
  ]..sort();
  final routineNames = [
    for (final r in await RoutineRepo(db).watchAll().first) r.routine.name,
  ];
  await Clipboard.setData(
    ClipboardData(text: claudeInstructions(names, routineNames: routineNames)),
  );
  messenger.showSnackBar(
    const SnackBar(
      content: Text(
        'Instructions copied. Paste them into a Claude project or chat.',
      ),
    ),
  );
}

enum _Source { file, clipboard }

/// Asks for a file (Drive, Downloads…) or the clipboard, parses it and
/// opens the preview.
Future<void> importFromClaudeFlow(BuildContext context, WidgetRef ref) async {
  final messenger = ScaffoldMessenger.of(context);
  final source = await showModalBottomSheet<_Source>(
    context: context,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.folder_open),
            title: const Text('Choose file'),
            subtitle: const Text('routines.yaml from Google Drive or Files'),
            onTap: () => Navigator.of(ctx).pop(_Source.file),
          ),
          ListTile(
            leading: const Icon(Icons.content_paste),
            title: const Text('Paste from clipboard'),
            subtitle: const Text("Claude's reply, copied from the chat"),
            onTap: () => Navigator.of(ctx).pop(_Source.clipboard),
          ),
        ],
      ),
    ),
  );
  if (source == null || !context.mounted) return;

  String? text;
  try {
    if (source == _Source.file) {
      final picked = await FilePicker.pickFiles(type: FileType.any);
      final path = picked.isEmpty ? null : picked.first.path;
      if (path == null) return;
      text = await File(path).readAsString();
    } else {
      text = (await Clipboard.getData(Clipboard.kTextPlain))?.text;
      if (text == null || text.trim().isEmpty) {
        messenger.showSnackBar(
          const SnackBar(content: Text('The clipboard is empty')),
        );
        return;
      }
    }
  } catch (e) {
    messenger.showSnackBar(SnackBar(content: Text('Could not read it: $e')));
    return;
  }

  final RoutineImport parsed;
  try {
    parsed = parseRoutineImport(text);
  } on FormatException catch (e) {
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Can't import this"),
        content: Text(e.message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
    return;
  }
  final db = ref.read(databaseProvider);
  final exercises = await db.select(db.exercises).get();
  final routines = await RoutineRepo(db).watchAll().first;
  if (!context.mounted) return;
  final done = await Navigator.of(context).push<ImportOutcome>(
    MaterialPageRoute(
      builder: (_) => RoutineImportScreen(
        file: parsed,
        exercises: exercises,
        routines: routines,
      ),
    ),
  );
  if (done != null) {
    messenger.showSnackBar(SnackBar(content: Text(done.message)));
  }
}

String _lineSummary(ResolvedExerciseLine l) {
  final line = l.line;
  final target = l.timed
      ? '${line.sets} × ${formatDuration(line.seconds ?? 30)}'
      : line.reps != null
      ? '${line.sets} × ${line.reps}'
      : '${line.sets} sets';
  final kg = !l.timed && line.weightKg != null
      ? ' · ${line.weightKg!.toStringAsFixed(line.weightKg! % 1 == 0 ? 0 : 1)} kg'
      : '';
  return '$target$kg · rest ${formatDuration(line.restSeconds)}';
}

String _typeLabel(SetType t) => switch (t) {
  SetType.weightReps => 'weight × reps',
  SetType.bodyweightReps => 'bodyweight reps',
  SetType.assisted => 'assisted reps',
  SetType.timed => 'timed',
};

/// What an import did, for the snackbar.
class ImportOutcome {
  const ImportOutcome(this.added, this.replaced);
  final int added;
  final int replaced;

  String get message {
    String n(int c) => '$c ${c == 1 ? 'routine' : 'routines'}';
    return [
      if (added > 0) 'Imported ${n(added)}',
      if (replaced > 0) '${added > 0 ? 'replaced' : 'Replaced'} ${n(replaced)}',
    ].join(', ');
  }
}

/// Shows what an import will create or replace; Import writes it all at
/// once. A routine named like an existing one replaces it unless its switch
/// is turned off, which keeps both.
class RoutineImportScreen extends ConsumerStatefulWidget {
  const RoutineImportScreen({
    super.key,
    required this.file,
    required this.exercises,
    required this.routines,
  });

  final RoutineImport file;
  final List<Exercise> exercises;
  final List<RoutineWithItems> routines;

  @override
  ConsumerState<RoutineImportScreen> createState() =>
      _RoutineImportScreenState();
}

class _RoutineImportScreenState extends ConsumerState<RoutineImportScreen> {
  bool _busy = false;
  final _keepBoth = <String>{};
  late ImportPreview _preview = _resolve();

  ImportPreview _resolve() => resolveImport(
    widget.file,
    exercises: widget.exercises,
    routines: widget.routines,
    keepBoth: _keepBoth,
  );

  void _setReplace(String existingName, bool replace) => setState(() {
    final key = existingName.toLowerCase();
    replace ? _keepBoth.remove(key) : _keepBoth.add(key);
    _preview = _resolve();
  });

  Future<void> _import() async {
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    final p = _preview;
    try {
      await applyImport(
        ref.read(databaseProvider),
        ref.read(appDocsDirProvider),
        p,
      );
      final replaced = p.routines
          .where((r) => r.replacesRoutineId != null)
          .length;
      if (mounted) {
        Navigator.of(context)
            .pop(ImportOutcome(p.routines.length - replaced, replaced));
      }
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Import failed: $e')));
      if (mounted) setState(() => _busy = false);
    }
  }

  String _exerciseName(ResolvedExerciseLine l, Map<String, String> names) =>
      l.exerciseId != null
      ? names[l.exerciseId] ?? l.line.exercise
      : _preview.toCreate[l.createIndex!].name;

  @override
  Widget build(BuildContext context) {
    final p = _preview;
    final theme = Theme.of(context);
    final names = {
      for (final e
          in ref.watch(_allExercisesProvider).value ?? const <Exercise>[])
        e.id: e.name,
    };
    return Scaffold(
      appBar: AppBar(title: const Text('Import from Claude')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 16),
        children: [
          for (final e in p.errors)
            ListTile(
              leading: Icon(
                Icons.error_outline,
                color: theme.colorScheme.error,
              ),
              title: Text(e),
            ),
          for (final w in p.warnings)
            ListTile(leading: const Icon(Icons.info_outline), title: Text(w)),
          for (final r in p.routines) ...[
            ExpansionTile(
              key: ValueKey('import-${r.name}'),
              title: Text(r.name),
              subtitle: Text(
                '${r.replacesRoutineId != null ? 'Replaces yours · ' : ''}'
                '${r.exerciseLineCount} '
                '${r.exerciseLineCount == 1 ? 'exercise' : 'exercises'} · '
                '${r.timesPerWeek}× per week',
              ),
              children: [
                for (final l in r.lines)
                  switch (l) {
                    ResolvedExerciseLine() => ListTile(
                      dense: true,
                      title: Text(_exerciseName(l, names)),
                      subtitle: Text(_lineSummary(l)),
                      trailing: l.createIndex != null
                          ? const Chip(label: Text('new'))
                          : null,
                    ),
                    ResolvedBlockLine(:final name) => ListTile(
                      dense: true,
                      leading: const Icon(Icons.link),
                      title: Text(name),
                    ),
                  },
              ],
            ),
            if (r.clashesWith case final existing?)
              SwitchListTile(
                key: ValueKey('replace-$existing'),
                dense: true,
                contentPadding: const EdgeInsets.only(left: 32, right: 16),
                title: Text('Replace your "$existing"'),
                subtitle: Text(
                  r.replacesRoutineId != null
                      ? 'History, plan and links to it are kept'
                      : 'Off: imported beside it as "${r.name}"',
                ),
                value: r.replacesRoutineId != null,
                onChanged: (on) => _setReplace(existing, on),
              ),
          ],
          if (p.notes.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 24, 16, 4),
              child: Text(
                'Exercise notes (${p.notes.length})',
                style: theme.textTheme.titleSmall,
              ),
            ),
            for (final n in p.notes)
              ListTile(
                dense: true,
                leading: const Icon(Icons.sticky_note_2_outlined),
                title: Text(n.exerciseName),
                subtitle: Text(n.text),
              ),
          ],
          if (p.toCreate.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 24, 16, 4),
              child: Text(
                'New exercises (${p.toCreate.length})',
                style: theme.textTheme.titleSmall,
              ),
            ),
            for (final e in p.toCreate)
              ListTile(
                dense: true,
                title: Text(e.name),
                subtitle: Text(
                  [
                    _typeLabel(e.setType),
                    e.category,
                    if (e.primary.isNotEmpty)
                      e.primary.map((m) => m.dbName).join(', '),
                    if (!e.described) 'details guessed',
                  ].join(' · '),
                ),
              ),
          ],
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: FilledButton.icon(
            onPressed: p.canImport && !_busy ? _import : null,
            icon: const Icon(Icons.download_done),
            label: Text(
              p.canImport
                  ? 'Import ${p.routines.length} '
                        '${p.routines.length == 1 ? 'routine' : 'routines'}'
                  : 'Fix the errors in Claude first',
            ),
          ),
        ),
      ),
    );
  }
}

final _allExercisesProvider = StreamProvider<List<Exercise>>(
  (ref) => ref.watch(exerciseRepoProvider).watchAll(includeArchived: true),
);

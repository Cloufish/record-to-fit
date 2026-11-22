import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/db.dart';
import '../../data/photo_repo.dart';
import '../../data/providers.dart';
import 'photos_screen.dart' show formatDay;

class PhotoCompareScreen extends ConsumerStatefulWidget {
  const PhotoCompareScreen({super.key});

  @override
  ConsumerState<PhotoCompareScreen> createState() => _PhotoCompareScreenState();
}

class _PhotoCompareScreenState extends ConsumerState<PhotoCompareScreen> {
  List<DateTime> _dates = const [];
  DateTime? _a;
  DateTime? _b;
  Map<Pose, (ProgressPhoto?, ProgressPhoto?)> _result = const {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final dates = await ref.read(photoRepoProvider).datesWithPhotos();
    if (!mounted) return;
    setState(() {
      _dates = dates; // newest first
      if (dates.isNotEmpty) {
        _a = dates.last; // oldest
        _b = dates.first; // newest
      }
    });
    await _refresh();
  }

  Future<void> _refresh() async {
    final a = _a, b = _b;
    if (a == null || b == null) return;
    final r = await ref.read(photoRepoProvider).compare(a, b);
    if (mounted) setState(() => _result = r);
  }

  Widget _datePicker(
    String label,
    DateTime? value,
    ValueChanged<DateTime> onPicked,
  ) => Expanded(
    child: DropdownButtonFormField<DateTime>(
      initialValue: value,
      isExpanded: true,
      decoration: InputDecoration(labelText: label),
      items: [
        for (final d in _dates)
          DropdownMenuItem(value: d, child: Text(formatDay(d))),
      ],
      onChanged: (d) {
        if (d != null) onPicked(d);
      },
    ),
  );

  @override
  Widget build(BuildContext context) {
    final repo = ref.watch(photoRepoProvider);
    return DefaultTabController(
      length: Pose.values.length,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Compare'),
          bottom: TabBar(
            tabs: [for (final p in Pose.values) Tab(text: p.label)],
          ),
        ),
        body: _dates.isEmpty
            ? const Center(child: Text('No photos yet'))
            : Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        _datePicker('Before', _a, (d) {
                          setState(() => _a = d);
                          _refresh();
                        }),
                        const SizedBox(width: 12),
                        _datePicker('After', _b, (d) {
                          setState(() => _b = d);
                          _refresh();
                        }),
                      ],
                    ),
                  ),
                  Expanded(
                    child: TabBarView(
                      children: [
                        for (final p in Pose.values)
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            child: Row(
                              children: [
                                Expanded(
                                  child: _Side(
                                    pose: p,
                                    photo: _result[p]?.$1,
                                    repo: repo,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: _Side(
                                    pose: p,
                                    photo: _result[p]?.$2,
                                    repo: repo,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

class _Side extends StatelessWidget {
  const _Side({required this.pose, required this.photo, required this.repo});
  final Pose pose;
  final ProgressPhoto? photo;
  final PhotoRepo repo;

  @override
  Widget build(BuildContext context) {
    final p = photo;
    if (p == null) return Center(child: Text('No ${pose.name} photo'));
    return Column(
      children: [
        Expanded(
          child: Image.file(
            repo.fileFor(p),
            fit: BoxFit.contain,
            cacheWidth: 800,
            errorBuilder: (_, _, _) => const Icon(Icons.broken_image),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(8),
          child: Text(formatDay(p.takenAt)),
        ),
      ],
    );
  }
}

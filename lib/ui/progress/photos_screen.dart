import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/db.dart';
import '../../data/photo_repo.dart';
import '../../data/providers.dart';
import 'photo_compare_screen.dart';
import '../common/insets.dart';

final progressPhotosProvider = StreamProvider<List<ProgressPhoto>>(
  (ref) => ref.watch(photoRepoProvider).watchAll(),
);

String formatDay(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

Pose? poseOf(String name) =>
    Pose.values.where((p) => p.name == name).firstOrNull;

/// Camera or gallery chooser, then the pose/date form for the picked image.
Future<void> pickProgressPhoto(BuildContext context) async {
  final source = await showModalBottomSheet<ImageSource>(
    context: context,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.photo_camera),
            title: const Text('Camera'),
            onTap: () => Navigator.pop(ctx, ImageSource.camera),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library),
            title: const Text('Gallery'),
            onTap: () => Navigator.pop(ctx, ImageSource.gallery),
          ),
        ],
      ),
    ),
  );
  if (source == null || !context.mounted) return;
  final x = await ImagePicker().pickImage(source: source);
  if (x == null || !context.mounted) return;
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => AddPhotoScreen(source: File(x.path)),
    ),
  );
}

class PhotosScreen extends ConsumerWidget {
  const PhotosScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final photos = ref.watch(progressPhotosProvider).value ?? const [];
    final repo = ref.watch(photoRepoProvider);
    // Group by calendar day; the list is already newest first.
    final groups = <DateTime, List<ProgressPhoto>>{};
    for (final p in photos) {
      final d = DateTime(p.takenAt.year, p.takenAt.month, p.takenAt.day);
      groups.putIfAbsent(d, () => []).add(p);
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text('Photos'),
        actions: [
          IconButton(
            tooltip: 'Compare',
            icon: const Icon(Icons.compare),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const PhotoCompareScreen(),
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        tooltip: 'Add photo',
        onPressed: () => pickProgressPhoto(context),
        child: const Icon(Icons.add),
      ),
      body: photos.isEmpty
          ? const Center(child: Text('No photos yet'))
          : CustomScrollView(
              slivers: [
                for (final e in groups.entries) ...[
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                      child: Text(
                        formatDay(e.key),
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    sliver: SliverGrid.builder(
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 3,
                            mainAxisSpacing: 4,
                            crossAxisSpacing: 4,
                          ),
                      itemCount: e.value.length,
                      itemBuilder: (_, i) {
                        final p = e.value[i];
                        return GestureDetector(
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => PhotoViewScreen(photo: p),
                            ),
                          ),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              Image.file(
                                repo.fileFor(p),
                                fit: BoxFit.cover,
                                cacheWidth: 300,
                                errorBuilder: (_, _, _) =>
                                    const Icon(Icons.broken_image),
                              ),
                              Positioned(
                                left: 4,
                                bottom: 4,
                                child: _PoseBadge(
                                  poseOf(p.pose)?.label ?? p.pose,
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ],
                SliverToBoxAdapter(
                  child: SizedBox(height: 88 + bottomInset(context)),
                ),
              ],
            ),
    );
  }
}

class _PoseBadge extends StatelessWidget {
  const _PoseBadge(this.label);
  final String label;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
    decoration: BoxDecoration(
      color: Colors.black54,
      borderRadius: BorderRadius.circular(8),
    ),
    child: Text(
      label,
      style: const TextStyle(color: Colors.white, fontSize: 11),
    ),
  );
}

/// Pose (required), date and note for a picked image, then saves it.
class AddPhotoScreen extends ConsumerStatefulWidget {
  const AddPhotoScreen({super.key, required this.source});
  final File source;

  @override
  ConsumerState<AddPhotoScreen> createState() => _AddPhotoScreenState();
}

class _AddPhotoScreenState extends ConsumerState<AddPhotoScreen> {
  Pose? _pose;
  DateTime _date = DateTime.now();
  final _note = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
    );
    if (d != null) {
      setState(
        () => _date = DateTime(
          d.year,
          d.month,
          d.day,
          _date.hour,
          _date.minute,
          _date.second,
        ),
      );
    }
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final note = _note.text.trim();
    try {
      await ref
          .read(photoRepoProvider)
          .add(
            widget.source,
            pose: _pose!,
            takenAt: _date,
            note: note.isEmpty ? null : note,
          );
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Could not save photo')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('New photo')),
      body: ListView(
        padding: withBottomInset(context, const EdgeInsets.all(16)),
        children: [
          SizedBox(
            height: 240,
            child: Image.file(
              widget.source,
              fit: BoxFit.contain,
              cacheWidth: 800,
            ),
          ),
          const SizedBox(height: 16),
          Text('Pose', style: Theme.of(context).textTheme.titleSmall),
          Wrap(
            spacing: 8,
            children: [
              for (final p in Pose.values)
                ChoiceChip(
                  label: Text(p.label),
                  selected: _pose == p,
                  onSelected: (_) => setState(() => _pose = p),
                ),
            ],
          ),
          const SizedBox(height: 16),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.event),
            title: Text(formatDay(_date)),
            onTap: _pickDate,
          ),
          TextField(
            controller: _note,
            decoration: const InputDecoration(labelText: 'Note (optional)'),
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _pose == null || _saving ? null : _save,
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }
}

class PhotoViewScreen extends ConsumerWidget {
  const PhotoViewScreen({super.key, required this.photo});
  final ProgressPhoto photo;

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete photo?'),
        content: const Text('This cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await ref.read(photoRepoProvider).delete(photo.id);
    if (context.mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.watch(photoRepoProvider);
    final pose = poseOf(photo.pose)?.label ?? photo.pose;
    return Scaffold(
      appBar: AppBar(
        title: Text('$pose - ${formatDay(photo.takenAt)}'),
        actions: [
          IconButton(
            tooltip: 'Delete',
            icon: const Icon(Icons.delete_outline),
            onPressed: () => _confirmDelete(context, ref),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: InteractiveViewer(
              child: Center(
                child: Image.file(repo.fileFor(photo), cacheWidth: 1600),
              ),
            ),
          ),
          if (photo.note != null && photo.note!.isNotEmpty)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(photo.note!),
            ),
        ],
      ),
    );
  }
}

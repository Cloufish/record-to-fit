import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../library/youtube_link.dart' show linkOpenerProvider;

final everkineticUri = Uri.https('github.com', '/everkinetic/data');
final workoutGuideUri = Uri.https('github.com', '/bryllim/workout-guide');
final drawingLicenceUri = Uri.https(
  'creativecommons.org',
  '/licenses/by-sa/4.0/',
);

/// Names the people who drew the exercises, as their licence asks.
class DrawingCreditsTile extends StatelessWidget {
  const DrawingCreditsTile({super.key});

  @override
  Widget build(BuildContext context) => ListTile(
    key: const Key('drawing-credits'),
    leading: const Icon(Icons.brush_outlined),
    title: const Text('Exercise drawings'),
    subtitle: const Text('Who drew them, and the licence'),
    onTap: () => showDialog<void>(
      context: context,
      builder: (_) => const _CreditsDialog(),
    ),
  );
}

class _CreditsDialog extends ConsumerWidget {
  const _CreditsDialog();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    Widget link(String title, String subtitle, Uri uri) => ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.open_in_new),
      onTap: () async {
        final messenger = ScaffoldMessenger.of(context);
        if (await ref.read(linkOpenerProvider).open(uri)) return;
        messenger.showSnackBar(SnackBar(content: Text("Couldn't open $uri")));
      },
    );
    return AlertDialog(
      title: const Text('Exercise drawings'),
      content: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'About half of the drawings come from two open collections. They '
              'were cropped, lined up and given even lines for this app. You '
              'may share and change them under the same licence.',
            ),
            const SizedBox(height: 8),
            link('Everkinetic', 'The original drawings', everkineticUri),
            link(
              'Workout Guide',
              '© 2026 Bryl Lim, partly based on Everkinetic',
              workoutGuideUri,
            ),
            link(
              'CC BY-SA 4.0',
              'The licence of these two collections',
              drawingLicenceUri,
            ),
            const SizedBox(height: 8),
            const Text('The other drawings were made for this app.'),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ],
    );
  }
}

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../library/youtube_link.dart' show linkOpenerProvider;

/// The published policy, the same address as in the Play Store listing.
final privacyPolicyUri = Uri.https(
  'github.com',
  '/Cloufish/record-to-fit/blob/main/docs/privacy-policy.md',
);

/// Opens the privacy policy in the browser.
class PrivacyPolicyTile extends ConsumerWidget {
  const PrivacyPolicyTile({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => ListTile(
    key: const Key('privacy-policy'),
    leading: const Icon(Icons.privacy_tip_outlined),
    title: const Text('Privacy policy'),
    subtitle: const Text('Your data stays on this phone unless you share it'),
    trailing: const Icon(Icons.open_in_new),
    onTap: () async {
      final messenger = ScaffoldMessenger.of(context);
      if (await ref.read(linkOpenerProvider).open(privacyPolicyUri)) return;
      messenger.showSnackBar(
        SnackBar(content: Text("Couldn't open $privacyPolicyUri")),
      );
    },
  );
}

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../domain/webhook.dart';

final webhookSettingsProvider = StreamProvider<WebhookSettings>(
  (ref) => ref.watch(settingsRepoProvider).watchWebhook(),
);

/// "today 18:42", "yesterday 07:05" or "3 Dec 18:42".
String webhookWhen(DateTime t, DateTime now) {
  String two(int n) => n.toString().padLeft(2, '0');
  final time = '${two(t.hour)}:${two(t.minute)}';
  final days = DateTime(
    now.year,
    now.month,
    now.day,
  ).difference(DateTime(t.year, t.month, t.day)).inDays;
  if (days == 0) return 'today $time';
  if (days == 1) return 'yesterday $time';
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${t.day} ${months[t.month - 1]} $time';
}

/// Settings for posting finished workouts to a webhook (n8n and the like).
class WebhookSection extends ConsumerWidget {
  const WebhookSection({super.key});

  Future<bool> _editTarget(
    BuildContext context,
    WidgetRef ref,
    WebhookSettings s,
  ) async {
    // Not disposed: the dialog still reads them while it animates closed.
    final url = TextEditingController(text: s.url ?? '');
    final secret = TextEditingController(text: s.secret ?? '');
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) {
          final valid = webhookUri(url.text) != null;
          return AlertDialog(
            title: const Text('Webhook address'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  key: const Key('webhook-url'),
                  controller: url,
                  autofocus: true,
                  keyboardType: TextInputType.url,
                  autocorrect: false,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText: 'URL',
                    hintText: 'https://n8n.example.com/webhook/…',
                    errorText: url.text.trim().isEmpty || valid
                        ? null
                        : 'Use an http:// or https:// address',
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  key: const Key('webhook-secret'),
                  controller: secret,
                  autocorrect: false,
                  decoration: const InputDecoration(
                    labelText: 'Secret (optional)',
                    helperText: 'Sent as the X-Webhook-Secret header',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                key: const Key('webhook-save'),
                onPressed: valid ? () => Navigator.of(ctx).pop(true) : null,
                child: const Text('Save'),
              ),
            ],
          );
        },
      ),
    );
    if (saved != true) return false;
    await ref
        .read(settingsRepoProvider)
        .setWebhookTarget(url: url.text, secret: secret.text);
    return true;
  }

  Future<void> _toggle(
    BuildContext context,
    WidgetRef ref,
    WebhookSettings s,
    bool on,
  ) async {
    if (on &&
        webhookUri(s.url) == null &&
        !await _editTarget(context, ref, s)) {
      return;
    }
    await ref.read(settingsRepoProvider).setWebhookEnabled(on);
  }

  Future<void> _test(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    messenger.showSnackBar(const SnackBar(content: Text('Sending test…')));
    final outcome = await ref.read(webhookServiceProvider).sendTest();
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            outcome.ok
                ? (outcome.reply ?? 'Test delivered.')
                : 'Test failed: ${outcome.error}',
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(webhookSettingsProvider).value;
    if (s == null) return const SizedBox.shrink();
    final now = ref.watch(workoutClockProvider)();
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final waiting = s.pending.length;
    return Column(
      children: [
        SwitchListTile(
          key: const Key('webhook-enabled'),
          secondary: const Icon(Icons.webhook),
          title: const Text('Send finished workouts'),
          subtitle: const Text(
            'Posts each finished workout as JSON, for example to an n8n '
            'Webhook node',
          ),
          value: s.enabled,
          onChanged: (on) => _toggle(context, ref, s, on),
        ),
        ListTile(
          key: const Key('webhook-address'),
          leading: const Icon(Icons.link),
          title: const Text('Address'),
          subtitle: Text(
            s.url == null
                ? 'Not set'
                : s.secret == null
                ? s.url!
                : '${s.url!}\nWith a secret',
          ),
          onTap: () => _editTarget(context, ref, s),
        ),
        ListTile(
          key: const Key('webhook-test'),
          leading: const Icon(Icons.send_outlined),
          title: const Text('Send test'),
          enabled: webhookUri(s.url) != null,
          onTap: () => _test(context, ref),
        ),
        if (s.lastSentAt != null || s.lastError != null || waiting > 0) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(72, 0, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 4,
              children: [
                if (s.lastSentAt != null)
                  Text(
                    'Last delivered ${webhookWhen(s.lastSentAt!, now)}',
                    style: theme.textTheme.bodySmall,
                  ),
                if (s.lastReply != null)
                  Text(
                    'Reply: ${s.lastReply}',
                    key: const Key('webhook-reply'),
                    style: theme.textTheme.bodySmall,
                  ),
                if (s.lastError != null)
                  Text(
                    s.lastError!,
                    key: const Key('webhook-error'),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.error,
                    ),
                  ),
                if (waiting > 0)
                  Text(
                    waiting == 1
                        ? '1 workout waiting to be sent'
                        : '$waiting workouts waiting to be sent',
                    key: const Key('webhook-waiting'),
                    style: theme.textTheme.bodySmall,
                  ),
              ],
            ),
          ),
          if (waiting > 0)
            ListTile(
              key: const Key('webhook-retry'),
              leading: const Icon(Icons.refresh),
              title: const Text('Send waiting workouts now'),
              onTap: () => ref.read(webhookServiceProvider).flush(),
            ),
        ],
      ],
    );
  }
}

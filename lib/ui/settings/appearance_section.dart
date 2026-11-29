import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../domain/appearance.dart';

/// Mode, accent colour and wallpaper colours.
class AppearanceSection extends ConsumerWidget {
  const AppearanceSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.watch(settingsRepoProvider);
    final a = ref.watch(appearanceProvider).value ?? Appearance.defaults;
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final m in AppearanceMode.values)
          RadioListTile<AppearanceMode>(
            key: Key('mode-${m.name}'),
            title: Text(m.label),
            value: m,
            // ignore: deprecated_member_use
            groupValue: a.mode,
            // ignore: deprecated_member_use
            onChanged: (v) {
              if (v != null) repo.setAppearanceMode(v);
            },
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Text('Accent', style: Theme.of(context).textTheme.bodyMedium),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              for (final c in AppAccent.values)
                Semantics(
                  label: c.label,
                  selected: !a.dynamic && c == a.accent,
                  button: true,
                  child: InkResponse(
                    key: Key('accent-${c.name}'),
                    onTap: () => repo.setAppAccent(c),
                    child: Opacity(
                      opacity: a.dynamic ? 0.4 : 1,
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: c.color,
                          shape: BoxShape.circle,
                          border: !a.dynamic && c == a.accent
                              ? Border.all(color: scheme.onSurface, width: 3)
                              : null,
                        ),
                        child: !a.dynamic && c == a.accent
                            ? Icon(
                                Icons.check,
                                size: 18,
                                color:
                                    ThemeData.estimateBrightnessForColor(
                                          c.color,
                                        ) ==
                                        Brightness.dark
                                    ? Colors.white
                                    : Colors.black,
                              )
                            : null,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        SwitchListTile(
          key: const Key('dynamic-color'),
          secondary: const Icon(Icons.wallpaper_outlined),
          title: const Text('Wallpaper colours'),
          subtitle: const Text(
            'Use colours from your wallpaper (Android 12+); otherwise the accent',
          ),
          value: a.dynamic,
          onChanged: repo.setDynamicColor,
        ),
      ],
    );
  }
}

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers.dart';
import '../../data/settings_repo.dart';

/// Chart/overview time range, shared by every Progress chart.
enum OverviewPeriod {
  threeMonths('3M', 13),
  sixMonths('6M', 26),
  year('Year', 52),
  all('All', null);

  const OverviewPeriod(this.label, this.weeks);
  final String label;
  final int? weeks;

  static OverviewPeriod fromName(String? name) => OverviewPeriod.values
      .firstWhere((p) => p.name == name, orElse: () => threeMonths);
}

enum ProgressSubTab {
  body('Body'),
  training('Training');

  const ProgressSubTab(this.label);
  final String label;

  static ProgressSubTab fromName(String? name) => ProgressSubTab.values
      .firstWhere((t) => t.name == name, orElse: () => body);
}

/// Remembered Progress tab choices (sub-tab, chart metric, range).
final progressPrefsProvider = StreamProvider<ProgressPrefs>(
  (ref) => ref.watch(settingsRepoProvider).watchProgressPrefs(),
);

/// The shared range, defaulting to 3 months until prefs load.
final progressRangeProvider = Provider<OverviewPeriod>(
  (ref) =>
      OverviewPeriod.fromName(ref.watch(progressPrefsProvider).value?.range),
);

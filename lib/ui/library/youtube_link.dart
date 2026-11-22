import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

/// YouTube search results page for [exerciseName].
Uri youtubeSearchUri(String exerciseName) =>
    Uri.https('www.youtube.com', '/results', {'search_query': exerciseName});

/// Opens external links; faked in tests.
abstract interface class LinkOpener {
  /// Returns false when nothing could handle [uri].
  Future<bool> open(Uri uri);
}

class UrlLauncherOpener implements LinkOpener {
  const UrlLauncherOpener();

  @override
  Future<bool> open(Uri uri) async {
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }
}

final linkOpenerProvider = Provider<LinkOpener>(
  (ref) => const UrlLauncherOpener(),
);

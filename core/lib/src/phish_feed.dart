import 'package:http/http.dart' as http;

/// Result of looking a link up in the phishing feed.
enum FeedMatch {
  /// Not in the feed (or the feed could not be downloaded).
  none,

  /// Another reported phishing URL lives on the same host.
  host,

  /// This exact URL is a reported phishing page.
  exact,
}

/// Free OpenPhish community feed: a plain text list of live phishing URLs,
/// refreshed by OpenPhish every few hours. No account and no API key.
/// https://openphish.com/phishing_feeds.html
class PhishFeed {
  PhishFeed({
    http.Client? client,
    this.feedUrl = 'https://openphish.com/feed.txt',
    this.maxAge = const Duration(hours: 6),
  }) : _client = client ?? http.Client();

  final http.Client _client;
  final String feedUrl;
  final Duration maxAge;

  Set<String> _urls = {};
  Set<String> _hosts = {};
  DateTime? _loadedAt;
  Future<void>? _loading;

  // Hosts shared by many unrelated users: one bad page there says nothing
  // about the rest, so only exact URL matches count on them.
  static const Set<String> _sharedHosts = {
    'docs.google.com',
    'sites.google.com',
    'forms.gle',
    'drive.google.com',
    'storage.googleapis.com',
    'firebasestorage.googleapis.com',
    'github.com',
    'raw.githubusercontent.com',
    'dropbox.com',
    'www.dropbox.com',
    'onedrive.live.com',
    '1drv.ms',
    'bit.ly',
    't.co',
    'tinyurl.com',
    'linktr.ee',
    'notion.site',
    'www.notion.so',
  };

  /// Number of URLs currently loaded (0 if the download failed).
  int get size => _urls.length;
  DateTime? get loadedAt => _loadedAt;

  /// Downloads the feed if it is missing or older than [maxAge].
  /// Never throws: with no internet the checker still works without it.
  Future<void> refresh() {
    final fresh =
        _loadedAt != null && DateTime.now().difference(_loadedAt!) < maxAge;
    if (fresh) return Future.value();
    return _loading ??= _download().whenComplete(() => _loading = null);
  }

  Future<void> _download() async {
    try {
      final res = await _client
          .get(Uri.parse(feedUrl))
          .timeout(const Duration(seconds: 15));
      if (res.statusCode != 200) return;
      final urls = <String>{};
      final hosts = <String>{};
      for (final line in res.body.split('\n')) {
        final u = line.trim();
        if (u.isEmpty) continue;
        urls.add(_norm(u));
        final host = Uri.tryParse(u)?.host.toLowerCase();
        if (host != null && host.isNotEmpty) hosts.add(host);
      }
      if (urls.isEmpty) return;
      _urls = urls;
      _hosts = hosts;
      _loadedAt = DateTime.now();
    } catch (_) {
      // Offline or blocked: keep whatever was loaded before.
    }
  }

  /// Checks every URL in the redirect chain; the strongest match wins.
  FeedMatch check(Iterable<String> urls) {
    var best = FeedMatch.none;
    for (final url in urls) {
      if (_urls.contains(_norm(url))) return FeedMatch.exact;
      final host = Uri.tryParse(url)?.host.toLowerCase() ?? '';
      if (host.isNotEmpty &&
          !_sharedHosts.contains(host) &&
          _hosts.contains(host)) {
        best = FeedMatch.host;
      }
    }
    return best;
  }

  /// Loads a feed from text directly (used by tests).
  void loadFromText(String text) {
    _urls = {};
    _hosts = {};
    for (final line in text.split('\n')) {
      final u = line.trim();
      if (u.isEmpty) continue;
      _urls.add(_norm(u));
      final host = Uri.tryParse(u)?.host.toLowerCase();
      if (host != null && host.isNotEmpty) _hosts.add(host);
    }
    _loadedAt = DateTime.now();
  }

  static String _norm(String url) {
    var u = url.trim().toLowerCase();
    u = u.replaceFirst(RegExp(r'^https?://'), '');
    u = u.replaceFirst(RegExp(r'^www\.'), '');
    while (u.endsWith('/')) {
      u = u.substring(0, u.length - 1);
    }
    return u;
  }
}

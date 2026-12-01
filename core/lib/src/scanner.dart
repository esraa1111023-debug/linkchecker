import 'analyzer.dart';
import 'inspector.dart';
import 'models.dart';
import 'phish_feed.dart';

/// Full link check: follow redirects, look the chain up in the phishing feed,
/// run the offline rules. Used on the phone and on the test server alike.
class LinkScanner {
  LinkScanner({UrlInspectorService? inspector, PhishFeed? feed})
      : _inspector = inspector ?? UrlInspectorService(),
        feed = feed ?? PhishFeed();

  final UrlInspectorService _inspector;
  final PhishFeed feed;

  Future<ScanResult> scan(String rawUrl, {String languageCode = 'en'}) async {
    // Feed download and redirect inspection run at the same time.
    final results = await Future.wait([
      _inspector.inspect(rawUrl),
      feed.refresh(),
    ]);
    final inspection = results[0] as UrlInspectionOutput;

    final match = feed.check([
      inspection.originalUrl,
      ...inspection.redirects.map((h) => h.url),
      inspection.finalUrl,
    ]);

    final analysis = const LocalAnalyzer().analyze(
      languageCode: languageCode,
      originalUrl: inspection.originalUrl,
      finalUrl: inspection.finalUrl,
      redirects: inspection.redirects,
      metadata: inspection.metadata,
      feedMatch: match,
    );

    return ScanResult(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      originalUrl: inspection.originalUrl,
      finalUrl: inspection.finalUrl,
      scannedAt: DateTime.now(),
      status: analysis.recommendedStatus,
      redirects: inspection.redirects,
      metadata: inspection.metadata,
      analysis: analysis,
    );
  }
}

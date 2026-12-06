import 'package:test/test.dart';
import 'package:linkcheck_core/linkcheck_core.dart';

LinkAnalysis analyze(String url,
    {List<String> via = const [],
    FeedMatch feed = FeedMatch.none,
    int code = 200,
    String? title}) {
  final u = Uri.parse(url);
  final hops = [
    for (final v in via)
      RedirectHop(url: v, statusCode: 301, domain: Uri.parse(v).host),
    RedirectHop(url: url, statusCode: code, domain: u.host),
  ];
  return const LocalAnalyzer().analyze(
    languageCode: 'en',
    originalUrl: hops.first.url,
    finalUrl: url,
    redirects: hops,
    metadata:
        UrlMetadata(domain: u.host, isHttps: u.scheme == 'https', title: title),
    feedMatch: feed,
  );
}

SecurityStatus rate(String url, {List<String> via = const []}) =>
    analyze(url, via: via).recommendedStatus;

void main() {
  test('OpenPhish exact match is dangerous even on a clean-looking URL', () {
    expect(
        analyze('https://example.com/a', feed: FeedMatch.exact)
            .recommendedStatus,
        SecurityStatus.dangerous);
  });

  test('feed lookup normalises scheme, www and trailing slash', () {
    final f = PhishFeed()
      ..loadFromText(
          'https://evil.example/login/\nhttp://docs.google.com/forms/x\n');
    expect(f.check(['http://www.evil.example/login']), FeedMatch.exact);
    expect(f.check(['https://evil.example/other']), FeedMatch.host);
    // Shared hosts only match exactly.
    expect(f.check(['https://docs.google.com/forms/other']), FeedMatch.none);
    expect(f.check(['https://good.example/']), FeedMatch.none);
  });

  test('user site on github.io is not treated as official GitHub', () {
    final a = analyze('https://paypal-login.github.io/',
        code: 404, title: 'Site not found · GitHub Pages');
    expect(a.recommendedStatus, SecurityStatus.dangerous);
    expect(a.expectedOwner, isNot('Github'));
    expect(a.securityBullets.any((b) => b.contains('title')), isFalse);
    final score = int.parse(
        RegExp(r'(\d+)/100').firstMatch(a.securitySummary)!.group(1)!);
    expect(score, inInclusiveRange(45, 100));
  });

  test('official sites are safe', () {
    expect(rate('https://www.youtube.com/watch?v=abc'), SecurityStatus.safe);
    expect(rate('https://www.paypal.com/signin'), SecurityStatus.safe);
    expect(rate('https://uokufa.edu.iq/'), SecurityStatus.safe);
    expect(
        rate('https://github.com/flutter/flutter', via: ['https://bit.ly/x']),
        SecurityStatus.safe);
  });

  test('phishing is dangerous', () {
    expect(rate('https://paypa1.com/login'), SecurityStatus.dangerous);
    expect(rate('https://paypal-secure-login.xyz/verify'),
        SecurityStatus.dangerous);
    expect(rate('http://192.168.1.5/bank/login'), SecurityStatus.dangerous);
    expect(rate('https://free-gift.top/app.apk'), SecurityStatus.dangerous);
    expect(rate('https://xn--pypal-4ve.com/'), isNot(SecurityStatus.safe));
  });

  test('odd but not proven is suspicious', () {
    expect(rate('http://example.com/'), SecurityStatus.suspicious);
  });

  test('an IP address is shown whole as the owner, not cut to "1.1"', () {
    expect(analyze('http://192.168.1.1/admin').expectedOwner, '192.168.1.1');
  });

  test('an IP address is not called an auto-generated domain', () {
    expect(analyze('http://192.168.100.200/').securityBullets.join(' '),
        isNot(contains('auto-generated')));
  });
}

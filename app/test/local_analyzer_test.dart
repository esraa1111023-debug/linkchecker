import 'package:flutter_test/flutter_test.dart';
import 'package:url_unshortener/models/scan_result.dart';
import 'package:url_unshortener/services/local_analyzer.dart';

SecurityStatus rate(String url, {List<String> via = const []}) {
  final u = Uri.parse(url);
  final hops = [
    for (final v in via)
      RedirectHop(url: v, statusCode: 301, domain: Uri.parse(v).host),
    RedirectHop(url: url, statusCode: 200, domain: u.host),
  ];
  return const LocalAnalyzer()
      .analyze(
        languageCode: 'en',
        originalUrl: hops.first.url,
        finalUrl: url,
        redirects: hops,
        metadata: UrlMetadata(domain: u.host, isHttps: u.scheme == 'https'),
      )
      .recommendedStatus;
}

void main() {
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
}

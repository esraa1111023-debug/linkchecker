import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:linkcheck_core/linkcheck_core.dart';
import 'package:test/test.dart';

/// A scanner whose network is fake: [handler] answers every request, and the
/// phishing feed is empty.
LinkScanner fakeScanner(Future<http.Response> Function(http.Request) handler) {
  final client = MockClient(handler);
  return LinkScanner(
    inspector: UrlInspectorService(client: client),
    feed: PhishFeed(client: MockClient((_) async => http.Response('', 404))),
  );
}

void main() {
  group('private addresses are never opened (SSRF)', () {
    for (final host in [
      '127.0.0.1',
      'localhost',
      '10.0.0.5',
      '172.20.1.1',
      '192.168.1.1',
      '169.254.169.254',
      '[::1]',
    ]) {
      test(host, () async {
        expect(await UrlInspectorService.isPrivateHost(host), isTrue);
      });
    }

    test('public address is allowed', () async {
      expect(await UrlInspectorService.isPrivateHost('8.8.8.8'), isFalse);
    });

    test('a redirect into the local network is stopped, not followed',
        () async {
      final opened = <String>[];
      final scanner = fakeScanner((req) async {
        opened.add(req.url.toString());
        return http.Response('', 302,
            headers: {'location': 'http://169.254.169.254/latest/meta-data/'});
      });
      final r = await scanner.scan('https://93.184.216.34/go');
      expect(opened, ['https://93.184.216.34/go']);
      expect(r.redirects.last.failure, RedirectHop.failurePrivate);
      expect(r.status, SecurityStatus.dangerous);
    });
  });

  test('a dead link still gets a verdict from its address', () async {
    final scanner =
        fakeScanner((req) async => throw http.ClientException('host lookup'));
    final r =
        await scanner.scan('http://paypal-login-verify.tk/account/update');
    expect(r.redirects.single.failure, RedirectHop.failureUnreachable);
    expect(r.status, SecurityStatus.dangerous);
    expect(
        r.analysis!.securityBullets.join(' '), contains('could not be opened'));
  });

  test('only http and https links are accepted', () async {
    final scanner = fakeScanner((req) async => http.Response('', 200));
    for (final bad in [
      'ftp://example.com/x',
      'javascript:alert(1)',
      'file:///etc/passwd'
    ]) {
      expect(() => scanner.scan(bad), throwsFormatException, reason: bad);
    }
  });
}

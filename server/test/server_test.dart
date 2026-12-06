import 'dart:convert';

import 'package:linkcheck_core/linkcheck_core.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

import '../bin/server.dart';

void main() {
  final handler = buildHandler(LinkScanner());

  Future<Response> get(String path) =>
      Future.value(handler(Request('GET', Uri.parse('http://localhost$path'))));

  test('home page is served', () async {
    final res = await get('/');
    expect(res.statusCode, 200);
    expect(await res.readAsString(), contains('Link checker test server'));
  });

  test('missing url is a 400', () async {
    expect((await get('/api/check')).statusCode, 400);
  });

  test('checks a real link end to end', () async {
    final res = await get(
        '/api/check?url=${Uri.encodeComponent('https://google.com@example.com/login/verify-account.apk')}');
    expect(res.statusCode, 200);
    final body = jsonDecode(await res.readAsString());
    expect(body['status'], 'dangerous');
    expect(body['finalUrl'], contains('example.com'));
  }, timeout: const Timeout(Duration(seconds: 40)));

  test('non-http link is a 400 with a clear message', () async {
    final res = await get(
        '/api/check?url=${Uri.encodeComponent('file:///etc/passwd')}');
    expect(res.statusCode, 400);
    expect(await res.readAsString(), contains('Only http'));
  });

  test('server refuses to open its own machine (SSRF)', () async {
    final res = await get(
        '/api/check?url=${Uri.encodeComponent('http://127.0.0.1:22/')}');
    expect(res.statusCode, 200);
    final body = jsonDecode(await res.readAsString());
    expect(body['redirects'].last['failure'], 'private');
    expect(body['status'], 'dangerous');
  });
}

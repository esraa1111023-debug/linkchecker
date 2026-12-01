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
}

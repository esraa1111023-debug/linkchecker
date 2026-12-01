import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:linkcheck_core/linkcheck_core.dart';

/// Asks the test server (server/ in this repo) to expand and check a link,
/// so the phone never contacts the link itself.
class ServerClient {
  ServerClient({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  Future<ScanResult> check(
    String serverUrl,
    String link, {
    required String languageCode,
  }) async {
    var base = serverUrl.trim();
    if (!base.contains('://')) base = 'http://$base';
    final uri = Uri.parse(base).replace(
      path: '/api/check',
      queryParameters: {'url': link, 'lang': languageCode},
    );
    final res = await _client.get(uri).timeout(const Duration(seconds: 45));
    final body = jsonDecode(utf8.decode(res.bodyBytes));
    if (res.statusCode != 200 || body is! Map<String, dynamic>) {
      throw Exception(body is Map ? body['error'] : 'HTTP ${res.statusCode}');
    }
    return ScanResult.fromJson(body);
  }
}

import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;

import '../models/scan_result.dart';

class UrlInspectionOutput {
  const UrlInspectionOutput({
    required this.originalUrl,
    required this.finalUrl,
    required this.redirects,
    required this.metadata,
    required this.baselineStatus,
  });

  final String originalUrl;
  final String finalUrl;
  final List<RedirectHop> redirects;
  final UrlMetadata metadata;
  final SecurityStatus baselineStatus;
}

class UrlInspectorService {
  UrlInspectorService({http.Client? client})
      : _client = client ?? http.Client();

  final http.Client _client;
  static const int _maxHops = 10;
  static const Duration _timeout = Duration(seconds: 10);
  static const String _userAgent =
      'Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0 Mobile Safari/537.36';

  Future<UrlInspectionOutput> inspect(String rawUrl) async {
    var normalized = rawUrl.trim();
    if (!normalized.contains('://')) normalized = 'https://$normalized';
    Uri currentUri = Uri.parse(normalized);

    final hops = <RedirectHop>[];
    final visited = <String>{};
    http.StreamedResponse? finalResponse;

    for (var i = 0; i < _maxHops; i++) {
      final currentStr = currentUri.toString();
      if (!visited.add(currentStr)) {
        break;
      }

      final request = http.Request('GET', currentUri)
        ..followRedirects = false
        ..headers['User-Agent'] = _userAgent
        ..headers['Accept'] =
            'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8';

      final streamed = await _client.send(request).timeout(_timeout);
      final statusCode = streamed.statusCode;

      hops.add(
        RedirectHop(
          url: currentStr,
          statusCode: statusCode,
          domain: currentUri.host,
        ),
      );

      if (_isRedirect(statusCode)) {
        final location = streamed.headers['location'];
        await streamed.stream.drain<void>();
        if (location == null || location.trim().isEmpty) {
          finalResponse = streamed;
          break;
        }
        currentUri = currentUri.resolve(location.trim());
        continue;
      }

      finalResponse = streamed;
      break;
    }

    String? bodySnippet;
    String? contentType;
    if (finalResponse != null) {
      contentType = finalResponse.headers['content-type'];
      final isHtml = contentType == null ||
          contentType.toLowerCase().contains('text/html') ||
          contentType.toLowerCase().contains('application/xhtml');

      if (isHtml) {
        bodySnippet = await _readLimitedBody(finalResponse.stream);
      } else {
        await finalResponse.stream.drain<void>();
      }
    }

    final metadata = _extractMetadata(
      finalUri: currentUri,
      contentType: contentType,
      html: bodySnippet,
    );

    final baselineStatus = _evaluateBaselineStatus(
      finalUri: currentUri,
      hops: hops,
    );

    return UrlInspectionOutput(
      originalUrl: normalized,
      finalUrl: currentUri.toString(),
      redirects: hops,
      metadata: metadata,
      baselineStatus: baselineStatus,
    );
  }

  bool _isRedirect(int statusCode) {
    return statusCode == 301 ||
        statusCode == 302 ||
        statusCode == 303 ||
        statusCode == 307 ||
        statusCode == 308;
  }

  Future<String> _readLimitedBody(http.ByteStream stream) async {
    final bytes = <int>[];
    const maxBytes = 65536;
    await for (final chunk in stream) {
      final remaining = maxBytes - bytes.length;
      if (remaining <= 0) break;
      if (chunk.length <= remaining) {
        bytes.addAll(chunk);
      } else {
        bytes.addAll(chunk.sublist(0, remaining));
        break;
      }
    }
    return utf8.decode(bytes, allowMalformed: true);
  }

  UrlMetadata _extractMetadata({
    required Uri finalUri,
    required String? contentType,
    required String? html,
  }) {
    String? title;
    String? description;

    if (html != null && html.isNotEmpty) {
      title = _matchFirst(
            html,
            RegExp(
              r'<title[^>]*>(.*?)</title>',
              caseSensitive: false,
              dotAll: true,
            ),
          ) ??
          _matchMetaTag(html, 'og:title');

      description = _matchMetaTag(html, 'description') ??
          _matchMetaTag(html, 'og:description');
    }

    return UrlMetadata(
      domain: finalUri.host,
      isHttps: finalUri.scheme.toLowerCase() == 'https',
      title: _cleanHtmlText(title),
      description: _cleanHtmlText(description),
      contentType: contentType?.split(';').first.trim(),
    );
  }

  String? _matchFirst(String input, RegExp pattern) {
    final match = pattern.firstMatch(input);
    return match?.group(1);
  }

  String? _matchMetaTag(String html, String nameOrProperty) {
    final escaped = RegExp.escape(nameOrProperty);
    final pattern1 = RegExp(
      '<meta[^>]+(?:name|property)=["\']$escaped["\'][^>]+content=["\']([^"\']*)["\']',
      caseSensitive: false,
      dotAll: true,
    );
    final pattern2 = RegExp(
      '<meta[^>]+content=["\']([^"\']*)["\'][^>]+(?:name|property)=["\']$escaped["\']',
      caseSensitive: false,
      dotAll: true,
    );
    return _matchFirst(html, pattern1) ?? _matchFirst(html, pattern2);
  }

  String? _cleanHtmlText(String? raw) {
    if (raw == null) return null;
    final cleaned = raw
        .replaceAll(RegExp(r'\s+'), ' ')
        .replaceAll('&amp;', '&')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .trim();
    return cleaned.isEmpty ? null : cleaned;
  }

  SecurityStatus _evaluateBaselineStatus({
    required Uri finalUri,
    required List<RedirectHop> hops,
  }) {
    final host = finalUri.host.toLowerCase();
    final full = finalUri.toString().toLowerCase();

    final isIpHost = RegExp(r'^\d{1,3}(\.\d{1,3}){3}$').hasMatch(host);
    final hasSuspiciousTld = host.endsWith('.tk') ||
        host.endsWith('.ml') ||
        host.endsWith('.ga') ||
        host.endsWith('.cf') ||
        host.endsWith('.gq') ||
        host.endsWith('.xyz');
    final hasPhishingWords = full.contains('verify-account') ||
        full.contains('login-update') ||
        full.contains('secure-signin') ||
        full.contains('wallet-connect');

    // user@host tricks (https://paypal.com@evil.tk) and punycode look-alikes.
    final hasUserInfo =
        hops.any((h) => Uri.tryParse(h.url)?.userInfo.isNotEmpty ?? false);
    final isPunycode = host.split('.').any((p) => p.startsWith('xn--'));

    if (isIpHost || hasPhishingWords || hasUserInfo) {
      return SecurityStatus.dangerous;
    }

    if (finalUri.scheme.toLowerCase() != 'https' ||
        hasSuspiciousTld ||
        isPunycode ||
        hops.length > 4) {
      return SecurityStatus.suspicious;
    }

    return SecurityStatus.safe;
  }
}

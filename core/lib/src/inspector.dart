import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;

import 'models.dart';

class UrlInspectionOutput {
  const UrlInspectionOutput({
    required this.originalUrl,
    required this.finalUrl,
    required this.redirects,
    required this.metadata,
  });

  final String originalUrl;
  final String finalUrl;
  final List<RedirectHop> redirects;
  final UrlMetadata metadata;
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
    final Uri? parsed = Uri.tryParse(normalized);
    if (parsed == null ||
        (parsed.scheme != 'http' && parsed.scheme != 'https') ||
        parsed.host.isEmpty) {
      throw const FormatException(
          'Only http:// and https:// links can be checked.');
    }
    Uri currentUri = parsed;

    final hops = <RedirectHop>[];
    final visited = <String>{};
    http.StreamedResponse? finalResponse;

    for (var i = 0; i < _maxHops; i++) {
      final currentStr = currentUri.toString();
      if (!visited.add(currentStr)) {
        break;
      }

      // Never connect to the local network or the machine itself: on the
      // test server that would let anyone probe internal services (SSRF).
      if (await isPrivateHost(currentUri.host)) {
        hops.add(RedirectHop(
          url: currentStr,
          statusCode: 0,
          domain: currentUri.host,
          failure: RedirectHop.failurePrivate,
        ));
        break;
      }

      final request = http.Request('GET', currentUri)
        ..followRedirects = false
        ..headers['User-Agent'] = _userAgent
        ..headers['Accept'] =
            'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8';

      final http.StreamedResponse streamed;
      try {
        streamed = await _client.send(request).timeout(_timeout);
      } catch (_) {
        // Site down, domain gone, blocked or timed out: keep the chain so
        // far, and let the rules judge the link from its address alone.
        hops.add(RedirectHop(
          url: currentStr,
          statusCode: 0,
          domain: currentUri.host,
          failure: RedirectHop.failureUnreachable,
        ));
        break;
      }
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
        final next = currentUri.resolve(location.trim());
        if (next.scheme != 'http' && next.scheme != 'https') {
          finalResponse = null;
          break;
        }
        currentUri = next;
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

    return UrlInspectionOutput(
      originalUrl: normalized,
      finalUrl: currentUri.toString(),
      redirects: hops,
      metadata: metadata,
    );
  }

  /// True if [host] is, or resolves to, a loopback, private, link-local or
  /// otherwise non-public address (127.0.0.1, 10.x, 192.168.x, 169.254.x...).
  static Future<bool> isPrivateHost(String host) async {
    final h = host.startsWith('[') ? host.substring(1, host.length - 1) : host;
    List<InternetAddress> addresses;
    final literal = InternetAddress.tryParse(h);
    if (literal != null) {
      addresses = [literal];
    } else {
      try {
        addresses = await InternetAddress.lookup(h).timeout(_timeout);
      } catch (_) {
        return false; // unresolvable: the request itself will fail
      }
    }
    return addresses.any(_isPrivateAddress);
  }

  static bool _isPrivateAddress(InternetAddress a) {
    if (a.isLoopback || a.isLinkLocal || a.isMulticast) return true;
    final b = a.rawAddress;
    if (a.type == InternetAddressType.IPv4) {
      return b[0] == 0 ||
          b[0] == 10 ||
          (b[0] == 100 && b[1] >= 64 && b[1] <= 127) ||
          (b[0] == 172 && b[1] >= 16 && b[1] <= 31) ||
          (b[0] == 192 && b[1] == 168) ||
          b[0] >= 240;
    }
    // IPv6: unspecified (::), unique local (fc00::/7), IPv4-mapped private.
    if (b.every((x) => x == 0)) return true;
    if ((b[0] & 0xfe) == 0xfc) return true;
    final mapped = b.sublist(0, 10).every((x) => x == 0) &&
        b[10] == 0xff &&
        b[11] == 0xff;
    if (mapped) {
      return _isPrivateAddress(InternetAddress.fromRawAddress(
          b.sublist(12),
          type: InternetAddressType.IPv4));
    }
    return false;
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
}

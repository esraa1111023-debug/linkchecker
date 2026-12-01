import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/scan_result.dart';

/// Key baked in at build time:
///   flutter build apk --dart-define=GEMINI_API_KEY=...
/// It is never stored in the repository. A key the user enters in
/// Settings takes priority over it.
const String builtInGeminiApiKey = String.fromEnvironment('GEMINI_API_KEY');

class GeminiAiService {
  GeminiAiService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  static const String _model = String.fromEnvironment(
    'GEMINI_MODEL',
    defaultValue: 'gemini-2.5-flash',
  );
  static const Duration _timeout = Duration(seconds: 30);

  static const Map<String, dynamic> _responseSchema = {
    'type': 'OBJECT',
    'properties': {
      'expectedPageType': {'type': 'STRING'},
      'expectedOwner': {'type': 'STRING'},
      'expectedBehavior': {'type': 'STRING'},
      'securitySummary': {'type': 'STRING'},
      'securityBullets': {
        'type': 'ARRAY',
        'items': {'type': 'STRING'},
      },
      'recommendedStatus': {
        'type': 'STRING',
        'enum': ['safe', 'suspicious', 'dangerous'],
      },
    },
    'required': [
      'expectedPageType',
      'expectedOwner',
      'expectedBehavior',
      'securitySummary',
      'securityBullets',
      'recommendedStatus',
    ],
  };

  Future<AiAnalysis> analyzeUrl({
    required String apiKey,
    required String languageCode,
    required String originalUrl,
    required String finalUrl,
    required List<RedirectHop> redirects,
    required UrlMetadata metadata,
  }) async {
    final finalUri = Uri.tryParse(finalUrl);
    final outputLang = languageCode == 'ar' ? 'Arabic (العربية)' : 'English';
    final redirectSummary =
        redirects.map((h) => '${h.statusCode} -> ${h.url}').join('\n');

    final prompt = '''
You are a cybersecurity URL analyst and phishing detector.
All text values MUST be written in $outputLang.

Inspected data:
- Original URL: $originalUrl
- Final destination URL: $finalUrl
- Domain: ${metadata.domain}
- HTTPS: ${metadata.isHttps}
- Path: ${finalUri?.path ?? '/'}
- Query parameters: ${jsonEncode(finalUri?.queryParameters ?? const {})}
- Content-Type: ${metadata.contentType ?? 'unknown'}
- Page title: ${metadata.title ?? 'unavailable'}
- Page description: ${metadata.description ?? 'unavailable'}
- Redirect chain:
$redirectSummary

Tasks:
1. Predict the type of page that will open (e.g. banking login, video, product page, file download, checkout, social post, article) and what the user will see or be asked to do, even if metadata is missing.
2. Judge the domain: legitimate, or signs of impersonation, typosquatting, phishing or suspicious redirects.
3. Rate it strictly as "safe", "suspicious" or "dangerous" with short bullet reasons.
''';

    final uri = Uri.https(
      'generativelanguage.googleapis.com',
      '/v1beta/models/$_model:generateContent',
    );
    final body = jsonEncode({
      'contents': [
        {
          'parts': [
            {'text': prompt},
          ],
        },
      ],
      'generationConfig': {
        'temperature': 0.2,
        'responseMimeType': 'application/json',
        'responseSchema': _responseSchema,
        // Flash "thinking" adds seconds of latency; this task doesn't need it.
        'thinkingConfig': {'thinkingBudget': 0},
      },
    });

    final response = await _client
        .post(
          uri,
          headers: {
            'Content-Type': 'application/json',
            // Header, not ?key= query, so the key stays out of URL logs.
            'x-goog-api-key': apiKey.trim(),
          },
          body: body,
        )
        .timeout(_timeout);

    if (response.statusCode != 200) {
      throw GeminiApiException(response.statusCode, _errorMessage(response));
    }

    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    final text = (decoded['candidates'] as List?)
        ?.cast<Map<String, dynamic>>()
        .firstOrNull?['content']?['parts']
        ?.first?['text'] as String?;
    if (text == null || text.trim().isEmpty) {
      throw const FormatException('Empty response from Gemini API');
    }
    return AiAnalysis.fromJson(_extractJsonMap(text));
  }

  String _errorMessage(http.Response response) {
    try {
      final msg = jsonDecode(response.body)['error']?['message'];
      if (msg is String && msg.isNotEmpty) return msg;
    } catch (_) {}
    return 'HTTP ${response.statusCode}';
  }

  Map<String, dynamic> _extractJsonMap(String raw) {
    var cleaned = raw.trim();
    final start = cleaned.indexOf('{');
    final end = cleaned.lastIndexOf('}');
    if (start != -1 && end > start) {
      cleaned = cleaned.substring(start, end + 1);
    }
    final decoded = jsonDecode(cleaned);
    if (decoded is Map<String, dynamic>) return decoded;
    throw const FormatException('Invalid JSON structure from Gemini API');
  }
}

class GeminiApiException implements Exception {
  const GeminiApiException(this.statusCode, this.message);

  final int statusCode;
  final String message;

  @override
  String toString() => 'Gemini API error ($statusCode): $message';
}

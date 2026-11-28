import 'dart:convert';
import 'package:google_generative_ai/google_generative_ai.dart';

import '../models/scan_result.dart';

class GeminiAiService {
  static const String _modelName = 'gemini-2.0-flash';

  Future<AiAnalysis> analyzeUrl({
    required String apiKey,
    required String languageCode,
    required String originalUrl,
    required String finalUrl,
    required List<RedirectHop> redirects,
    required UrlMetadata metadata,
  }) async {
    final model = GenerativeModel(
      model: _modelName,
      apiKey: apiKey.trim(),
      generationConfig: GenerationConfig(
        temperature: 0.2,
        responseMimeType: 'application/json',
      ),
    );

    final finalUri = Uri.tryParse(finalUrl);
    final path = finalUri?.path ?? '/';
    final queryParams = finalUri?.queryParameters ?? const <String, String>{};
    final redirectSummary = redirects
        .map((h) => '${h.statusCode} -> ${h.url}')
        .join('\n');

    final isArabic = languageCode == 'ar';
    final outputLang = isArabic ? 'Arabic (العربية)' : 'English';

    final prompt = '''
You are a cybersecurity URL analyst and phishing detector.
Analyze the inspected URL and its metadata, and respond ONLY with a valid JSON object.
All text values in the JSON MUST be written in $outputLang.

Inspected Data:
- Original Shortened URL: $originalUrl
- Final Destination URL: $finalUrl
- Domain: ${metadata.domain}
- HTTPS / SSL: ${metadata.isHttps}
- URL Path: $path
- URL Query Parameters: ${jsonEncode(queryParams)}
- Content-Type: ${metadata.contentType ?? 'unknown'}
- Page Title: ${metadata.title ?? 'unavailable'}
- Page Description: ${metadata.description ?? 'unavailable'}
- Redirect Chain:
$redirectSummary

Tasks:
1. Destination Page Prediction: Analyze the URL path (e.g., /login, /watch, /product, /download), query parameters (e.g., id=, utm_, redirect=), domain, and metadata to accurately predict the exact type of page that will open (e.g., Banking Login Page, YouTube Video, E-commerce Product Page, File Download, Payment Checkout, Social Media Post, News Article) and describe in detail what the user will see or be asked to do upon opening it, even if preview metadata is blocked.
2. Source & Domain Reputation: Evaluate whether the domain is legitimate or shows signs of impersonation/phishing/typosquatting or suspicious redirects.
3. Final Security Rating: Classify strictly as one of: "safe", "suspicious", or "dangerous", with concise bullet points explaining why.

Required JSON schema:
{
  "expectedPageType": "string",
  "expectedOwner": "string",
  "expectedBehavior": "string",
  "securitySummary": "string",
  "securityBullets": ["string", "string"],
  "recommendedStatus": "safe" | "suspicious" | "dangerous"
}
''';

    final response = await model.generateContent([Content.text(prompt)]);
    final rawText = response.text?.trim() ?? '';
    if (rawText.isEmpty) {
      throw const FormatException('Empty response from Gemini API');
    }

    final jsonMap = _extractJsonMap(rawText);
    return AiAnalysis.fromJson(jsonMap);
  }

  Map<String, dynamic> _extractJsonMap(String raw) {
    var cleaned = raw.trim();
    if (cleaned.startsWith('```')) {
      cleaned = cleaned
          .replaceFirst(RegExp(r'^```(?:json)?\s*'), '')
          .replaceFirst(RegExp(r'\s*```$'), '')
          .trim();
    }

    final start = cleaned.indexOf('{');
    final end = cleaned.lastIndexOf('}');
    if (start != -1 && end != -1 && end > start) {
      cleaned = cleaned.substring(start, end + 1);
    }

    final decoded = jsonDecode(cleaned);
    if (decoded is Map<String, dynamic>) {
      return decoded;
    }
    throw const FormatException('Invalid JSON structure from Gemini API');
  }
}

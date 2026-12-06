import 'dart:convert';

enum SecurityStatus {
  safe,
  suspicious,
  dangerous;

  static SecurityStatus fromString(String? value) {
    switch (value?.toLowerCase().trim()) {
      case 'safe':
        return SecurityStatus.safe;
      case 'dangerous':
      case 'danger':
        return SecurityStatus.dangerous;
      case 'suspicious':
      case 'warning':
      default:
        return SecurityStatus.suspicious;
    }
  }
}

class RedirectHop {
  const RedirectHop({
    required this.url,
    required this.statusCode,
    required this.domain,
    this.failure,
  });

  /// Why this hop was not opened: [failurePrivate] or [failureUnreachable].
  /// Null when the request got an HTTP answer.
  static const String failurePrivate = 'private';
  static const String failureUnreachable = 'unreachable';

  final String url;
  final int statusCode;
  final String domain;
  final String? failure;

  Map<String, dynamic> toJson() => {
        'url': url,
        'statusCode': statusCode,
        'domain': domain,
        if (failure != null) 'failure': failure,
      };

  factory RedirectHop.fromJson(Map<String, dynamic> json) => RedirectHop(
        url: json['url'] as String? ?? '',
        statusCode: json['statusCode'] as int? ?? 0,
        domain: json['domain'] as String? ?? '',
        failure: json['failure'] as String?,
      );
}

class UrlMetadata {
  const UrlMetadata({
    required this.domain,
    required this.isHttps,
    this.title,
    this.description,
    this.contentType,
  });

  final String domain;
  final bool isHttps;
  final String? title;
  final String? description;
  final String? contentType;

  Map<String, dynamic> toJson() => {
        'domain': domain,
        'isHttps': isHttps,
        'title': title,
        'description': description,
        'contentType': contentType,
      };

  factory UrlMetadata.fromJson(Map<String, dynamic> json) => UrlMetadata(
        domain: json['domain'] as String? ?? '',
        isHttps: json['isHttps'] as bool? ?? false,
        title: json['title'] as String?,
        description: json['description'] as String?,
        contentType: json['contentType'] as String?,
      );
}

class LinkAnalysis {
  const LinkAnalysis({
    required this.expectedPageType,
    required this.expectedOwner,
    required this.expectedBehavior,
    required this.securitySummary,
    required this.securityBullets,
    required this.recommendedStatus,
  });

  final String expectedPageType;
  final String expectedOwner;
  final String expectedBehavior;
  final String securitySummary;
  final List<String> securityBullets;
  final SecurityStatus recommendedStatus;

  Map<String, dynamic> toJson() => {
        'expectedPageType': expectedPageType,
        'expectedOwner': expectedOwner,
        'expectedBehavior': expectedBehavior,
        'securitySummary': securitySummary,
        'securityBullets': securityBullets,
        'recommendedStatus': recommendedStatus.name,
      };

  factory LinkAnalysis.fromJson(Map<String, dynamic> json) {
    final rawBullets = json['securityBullets'];
    final bullets = rawBullets is List
        ? rawBullets.map((e) => e.toString()).toList()
        : <String>[];

    return LinkAnalysis(
      expectedPageType: json['expectedPageType'] as String? ?? '',
      expectedOwner: json['expectedOwner'] as String? ?? '',
      expectedBehavior: json['expectedBehavior'] as String? ?? '',
      securitySummary: json['securitySummary'] as String? ?? '',
      securityBullets: bullets,
      recommendedStatus:
          SecurityStatus.fromString(json['recommendedStatus'] as String?),
    );
  }
}

class ScanResult {
  const ScanResult({
    required this.id,
    required this.originalUrl,
    required this.finalUrl,
    required this.scannedAt,
    required this.status,
    required this.redirects,
    required this.metadata,
    this.analysis,
    this.analysisError,
  });

  final String id;
  final String originalUrl;
  final String finalUrl;
  final DateTime scannedAt;
  final SecurityStatus status;
  final List<RedirectHop> redirects;
  final UrlMetadata metadata;
  final LinkAnalysis? analysis;
  final String? analysisError;

  Map<String, dynamic> toJson() => {
        'id': id,
        'originalUrl': originalUrl,
        'finalUrl': finalUrl,
        'scannedAt': scannedAt.toIso8601String(),
        'status': status.name,
        'redirects': redirects.map((r) => r.toJson()).toList(),
        'metadata': metadata.toJson(),
        'analysis': analysis?.toJson(),
        'analysisError': analysisError,
      };

  factory ScanResult.fromJson(Map<String, dynamic> json) {
    final rawRedirects = json['redirects'];
    final redirects = rawRedirects is List
        ? rawRedirects
            .whereType<Map<String, dynamic>>()
            .map(RedirectHop.fromJson)
            .toList()
        : <RedirectHop>[];

    final rawMeta = json['metadata'];
    final metadata = rawMeta is Map<String, dynamic>
        ? UrlMetadata.fromJson(rawMeta)
        : const UrlMetadata(domain: '', isHttps: false);

    final rawAi = json['analysis'];
    final analysis =
        rawAi is Map<String, dynamic> ? LinkAnalysis.fromJson(rawAi) : null;

    return ScanResult(
      id: json['id'] as String? ?? '',
      originalUrl: json['originalUrl'] as String? ?? '',
      finalUrl: json['finalUrl'] as String? ?? '',
      scannedAt: DateTime.tryParse(json['scannedAt'] as String? ?? '') ??
          DateTime.now(),
      status: SecurityStatus.fromString(json['status'] as String?),
      redirects: redirects,
      metadata: metadata,
      analysis: analysis,
      analysisError: json['analysisError'] as String?,
    );
  }

  static List<ScanResult> decodeList(String raw) {
    final decoded = jsonDecode(raw);
    if (decoded is! List) return [];
    return decoded
        .whereType<Map<String, dynamic>>()
        .map(ScanResult.fromJson)
        .toList();
  }

  static String encodeList(List<ScanResult> items) =>
      jsonEncode(items.map((e) => e.toJson()).toList());
}

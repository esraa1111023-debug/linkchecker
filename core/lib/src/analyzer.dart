import 'models.dart';
import 'phish_feed.dart';

/// Offline, rule-based link analysis. No AI model and no API key: every
/// verdict comes from the fixed rules below, so each reason can be explained.
class LocalAnalyzer {
  const LocalAnalyzer();

  // Brand -> its real registrable domains.
  static const Map<String, List<String>> _brands = {
    'google': ['google.com', 'youtube.com', 'gmail.com', 'goo.gl', 'youtu.be'],
    'youtube': ['youtube.com', 'youtu.be'],
    'facebook': ['facebook.com', 'fb.com', 'fb.me', 'messenger.com'],
    'instagram': ['instagram.com'],
    'whatsapp': ['whatsapp.com', 'wa.me'],
    'telegram': ['telegram.org', 't.me', 'telegram.me'],
    'twitter': ['twitter.com', 'x.com', 't.co'],
    'tiktok': ['tiktok.com'],
    'snapchat': ['snapchat.com'],
    'linkedin': ['linkedin.com', 'lnkd.in'],
    'microsoft': ['microsoft.com', 'live.com', 'outlook.com', 'office.com'],
    'outlook': ['outlook.com', 'live.com', 'office.com'],
    'apple': ['apple.com', 'icloud.com'],
    'icloud': ['icloud.com', 'apple.com'],
    'amazon': ['amazon.com', 'amazon.ae', 'amzn.to', 'amazon.sa'],
    'paypal': ['paypal.com', 'paypal.me'],
    'netflix': ['netflix.com'],
    'binance': ['binance.com'],
    'github': ['github.com', 'github.io'],
    'dropbox': ['dropbox.com'],
    'steam': ['steampowered.com', 'steamcommunity.com'],
    'zaincash': ['zaincash.iq'],
    'qicard': ['qi.iq'],
  };

  static const Set<String> _shorteners = {
    'bit.ly',
    'tinyurl.com',
    'goo.gl',
    't.co',
    'is.gd',
    'ow.ly',
    'rb.gy',
    'cutt.ly',
    'shorturl.at',
    'tiny.cc',
    'buff.ly',
    'rebrand.ly',
    'bl.ink',
    'lnkd.in',
    'amzn.to',
    'youtu.be',
    'wa.me',
    't.me',
    's.id',
    'v.gd',
  };

  static const Set<String> _riskyTlds = {
    'tk',
    'ml',
    'ga',
    'cf',
    'gq',
    'xyz',
    'top',
    'click',
    'link',
    'zip',
    'mov',
    'country',
    'kim',
    'work',
    'rest',
    'fit',
    'icu',
    'buzz',
    'cam',
    'shop',
    'support',
    'live',
    'monster',
    'cyou',
    'sbs',
  };

  static const Set<String> _freeHosts = {
    'blogspot.com',
    'weebly.com',
    'wixsite.com',
    '000webhostapp.com',
    'firebaseapp.com',
    'web.app',
    'netlify.app',
    'vercel.app',
    'pages.dev',
    'workers.dev',
    'glitch.me',
    'herokuapp.com',
    'github.io',
    'ngrok.io',
    'ngrok-free.app',
    'trycloudflare.com',
    'duckdns.org',
    'sites.google.com',
    'forms.gle',
    'docs.google.com',
  };

  static const List<String> _lureWords = [
    'login',
    'signin',
    'sign-in',
    'verify',
    'verification',
    'account',
    'update',
    'secure',
    'security',
    'confirm',
    'password',
    'wallet',
    'bank',
    'billing',
    'invoice',
    'suspend',
    'unlock',
    'recover',
    'gift',
    'prize',
    'free',
    'bonus',
    'claim',
    'reward',
    'airdrop',
    'otp',
    'seed',
  ];

  static const Set<String> _dangerousExt = {
    'apk',
    'exe',
    'msi',
    'bat',
    'cmd',
    'scr',
    'js',
    'vbs',
    'jar',
    'ps1',
    'dmg',
    'pkg',
    'iso',
    'lnk',
    'hta',
  };
  static const Set<String> _archiveExt = {'zip', 'rar', '7z', 'tar', 'gz'};

  LinkAnalysis analyze({
    required String languageCode,
    required String originalUrl,
    required String finalUrl,
    required List<RedirectHop> redirects,
    required UrlMetadata metadata,
    FeedMatch feedMatch = FeedMatch.none,
  }) {
    final ar = languageCode == 'ar';
    String t(String en, String a) => ar ? a : en;

    final uri = Uri.tryParse(finalUrl) ?? Uri();
    final host = uri.host.toLowerCase();
    final reg = _registrable(host);
    final full = finalUrl.toLowerCase();
    final path = uri.path.toLowerCase();
    final ext = path.contains('.') ? path.split('.').last : '';

    var score = 0;
    final reasons = <String>[];
    void flag(int pts, String en, String a) {
      score += pts;
      reasons.add(t(en, a));
    }

    // --- Known phishing (OpenPhish feed) ---
    if (feedMatch == FeedMatch.exact) {
      flag(100, 'Listed as a live phishing page in the OpenPhish feed.',
          'مُدرج كصفحة تصيّد نشطة في قائمة OpenPhish.');
    } else if (feedMatch == FeedMatch.host) {
      flag(35, 'This site hosts other pages reported for phishing (OpenPhish).',
          'هذا الموقع يستضيف صفحات أخرى مُبلّغ عنها كتصيّد (OpenPhish).');
    }

    // --- Host checks ---
    final isIp =
        RegExp(r'^\d{1,3}(\.\d{1,3}){3}$').hasMatch(host) || host.contains(':');
    if (isIp) {
      flag(40, 'Destination is a raw IP address, not a domain name.',
          'الوجهة عنوان IP مباشر وليس اسم نطاق.');
    }
    if (host.split('.').any((p) => p.startsWith('xn--'))) {
      flag(30, 'Domain uses punycode (look-alike characters).',
          'النطاق يستخدم حروفًا مشابهة (Punycode) لخداع العين.');
    }
    final allUris = [...redirects.map((h) => Uri.tryParse(h.url)), uri];
    if (allUris.any((u) => u != null && u.userInfo.isNotEmpty)) {
      flag(40, 'Link hides the real host behind "user@host".',
          'الرابط يخفي النطاق الحقيقي باستخدام "user@host".');
    }
    final tld = host.split('.').last;
    if (_riskyTlds.contains(tld)) {
      flag(15, 'Top-level domain .$tld is heavily abused for scams.',
          'امتداد النطاق ‎.$tld‎ شائع الاستخدام في الاحتيال.');
    }
    if (host.split('.').length > 4) {
      flag(10, 'Unusually many subdomains.',
          'عدد كبير غير معتاد من النطاقات الفرعية.');
    }
    if (!isIp &&
        (RegExp(r'-.*-').hasMatch(reg) || RegExp(r'\d{3,}').hasMatch(reg))) {
      flag(8, 'Domain name looks auto-generated (many hyphens/digits).',
          'اسم النطاق يبدو مولّدًا آليًا (شرطات أو أرقام كثيرة).');
    }
    final onFreeHost = _freeHosts.any((f) => host == f || host.endsWith('.$f'));
    if (onFreeHost) {
      flag(12, 'Hosted on a free hosting/tunnel service anyone can use.',
          'مستضاف على خدمة استضافة مجانية يمكن لأي شخص استخدامها.');
    }

    // --- Brand impersonation ---
    // A user's subdomain on a free host (paypal-login.github.io) is not
    // owned by the hosting brand.
    final isUserSite = onFreeHost && !_freeHosts.contains(host);
    String? brandOwner;
    var impersonates = false;
    for (final e in _brands.entries) {
      final legit =
          !isUserSite && e.value.any((d) => reg == d || host.endsWith('.$d'));
      if (legit) {
        brandOwner ??= e.key;
        continue;
      }
      final label = reg.split('.').first;
      final inHost = host.contains(e.key);
      final typo = _isTypo(label, e.key);
      if (inHost || typo) {
        flag(
            45,
            'Pretends to be ${_cap(e.key)} but is not on its official domain.',
            'ينتحل اسم ${_cap(e.key)} لكنه ليس على نطاقه الرسمي.');
        impersonates = true;
        break;
      }
    }

    // --- URL content ---
    if (uri.scheme != 'https') {
      flag(15, 'Connection is not encrypted (HTTP, no HTTPS).',
          'الاتصال غير مشفّر (HTTP بدون HTTPS).');
    }
    final lures = _lureWords.where(full.contains).toSet();
    if (lures.isNotEmpty && brandOwner == null) {
      flag(
          lures.length >= 2 ? 20 : 10,
          'Contains lure words: ${lures.take(4).join(', ')}.',
          'يحتوي كلمات استدراج: ${lures.take(4).join('، ')}.');
    }
    if (finalUrl.length > 150) {
      flag(5, 'Very long URL, often used to hide the real target.',
          'رابط طويل جدًا، يُستخدم غالبًا لإخفاء الهدف الحقيقي.');
    }
    if (RegExp(r'(redirect|url|next|goto|dest)=https?', caseSensitive: false)
        .hasMatch(finalUrl)) {
      flag(15, 'Contains another link inside it (open redirect).',
          'يحتوي رابطًا آخر بداخله (إعادة توجيه مفتوحة).');
    }
    if (_dangerousExt.contains(ext)) {
      flag(35, 'Downloads an executable/installable file (.$ext).',
          'يقوم بتنزيل ملف تنفيذي أو تثبيت (‎.$ext‎).');
    } else if (_archiveExt.contains(ext)) {
      flag(15, 'Downloads a compressed archive (.$ext).',
          'يقوم بتنزيل ملف مضغوط (‎.$ext‎).');
    }

    // --- Redirect chain ---
    final domains = redirects.map((h) => _registrable(h.domain)).toSet();
    final shortenerHops =
        redirects.where((h) => _shorteners.contains(h.domain)).length;
    if (shortenerHops >= 2) {
      flag(
          20,
          'Passes through $shortenerHops link shorteners (hiding the target).',
          'يمر عبر $shortenerHops خدمات اختصار (لإخفاء الوجهة).');
    }
    if (redirects.length > 4 || domains.length > 3) {
      flag(
          12,
          '${redirects.length} redirects across ${domains.length} domains.',
          '${redirects.length} عمليات تحويل عبر ${domains.length} نطاقات.');
    }
    if (redirects.any((h) => h.statusCode >= 400) ||
        (redirects.isNotEmpty && redirects.last.statusCode >= 400)) {
      flag(5, 'Destination returned an error (${redirects.last.statusCode}).',
          'الوجهة أعادت خطأ (${redirects.last.statusCode}).');
    }

    final failure = redirects.isEmpty ? null : redirects.last.failure;
    if (failure == RedirectHop.failurePrivate) {
      flag(
          30,
          'Points to a private or internal network address, so it was not opened.',
          'يشير إلى عنوان داخلي أو شبكة خاصة، لذلك لم يُفتح.');
    } else if (failure == RedirectHop.failureUnreachable) {
      flag(
          10,
          'The link could not be opened (site down, blocked, or the domain does not exist). Phishing pages are often taken down quickly.',
          'تعذّر فتح الرابط (الموقع متوقف أو محجوب أو النطاق غير موجود). صفحات التصيّد تُحذف غالبًا بسرعة.');
    }

    // Title mentions a brand that the domain doesn't belong to. Skipped on
    // error pages (a host's own 404 page names the host, e.g. GitHub).
    final title = (metadata.title ?? '').toLowerCase();
    final pageLoaded = failure == null &&
        (redirects.isEmpty || redirects.last.statusCode < 400);
    if (brandOwner == null && !impersonates && pageLoaded) {
      for (final b in _brands.keys) {
        if (title.contains(b) && !reasons.any((r) => r.contains(_cap(b)))) {
          flag(
              30,
              'Page title mentions ${_cap(b)} but the domain is not theirs.',
              'عنوان الصفحة يذكر ${_cap(b)} لكن النطاق ليس تابعًا لها.');
          break;
        }
      }
    }

    if (brandOwner != null) score -= 25;
    score = score.clamp(0, 100);

    final status = score >= 45
        ? SecurityStatus.dangerous
        : score >= 15
            ? SecurityStatus.suspicious
            : SecurityStatus.safe;

    if (reasons.isEmpty) {
      reasons.add(t('No warning signs found in the link or its redirects.',
          'لم تُكتشف أي علامات خطر في الرابط أو تحويلاته.'));
    }
    if (brandOwner != null) {
      reasons.insert(
          0,
          t('Official ${_cap(brandOwner)} domain.',
              'نطاق رسمي تابع لـ ${_cap(brandOwner)}.'));
    }

    final page = _predictPage(uri, host, ext, metadata, t);

    return LinkAnalysis(
      expectedPageType: page.$1,
      expectedOwner: brandOwner != null ? _cap(brandOwner) : reg,
      expectedBehavior: page.$2,
      securitySummary: switch (status) {
        SecurityStatus.safe => t('Looks safe (risk score $score/100).',
            'يبدو آمنًا (درجة الخطورة $score/100).'),
        SecurityStatus.suspicious => t(
            'Suspicious (risk score $score/100). Open only if you trust the sender.',
            'مشبوه (درجة الخطورة $score/100). لا تفتحه إلا إذا كنت تثق بالمرسل.'),
        SecurityStatus.dangerous => t(
            'Dangerous (risk score $score/100). Do not open or enter any data.',
            'خطير (درجة الخطورة $score/100). لا تفتحه ولا تُدخل أي بيانات.'),
      },
      securityBullets: reasons,
      recommendedStatus: status,
    );
  }

  (String, String) _predictPage(Uri uri, String host, String ext,
      UrlMetadata meta, String Function(String, String) t) {
    final p = uri.path.toLowerCase();
    final q = uri.query.toLowerCase();
    final ct = (meta.contentType ?? '').toLowerCase();
    bool has(List<String> w) => w.any((x) => p.contains(x));

    if (_dangerousExt.contains(ext) ||
        _archiveExt.contains(ext) ||
        ct.startsWith('application/') && !ct.contains('xhtml')) {
      return (
        t('File download', 'تنزيل ملف'),
        t('Your browser will start downloading a file.',
            'سيبدأ المتصفح بتنزيل ملف مباشرة.')
      );
    }
    if (ct.startsWith('image/')) {
      return (t('Image', 'صورة'), t('Shows an image.', 'يعرض صورة.'));
    }
    if (ct.startsWith('video/') ||
        host.contains('youtube') ||
        host == 'youtu.be' ||
        has(['/watch', '/video', '/reel', '/shorts'])) {
      return (
        t('Video', 'فيديو'),
        t('Opens a video page.', 'يفتح صفحة فيديو.')
      );
    }
    if (has(['login', 'signin', 'sign-in', 'auth', 'account', 'verify'])) {
      return (
        t('Login / account page', 'صفحة تسجيل دخول / حساب'),
        t('Will ask you to sign in or enter account details.',
            'سيطلب منك تسجيل الدخول أو إدخال بيانات حسابك.')
      );
    }
    if (has(['checkout', 'pay', 'billing', 'cart']) || q.contains('amount=')) {
      return (
        t('Payment / checkout', 'صفحة دفع'),
        t('Will ask for payment or card details.',
            'سيطلب منك الدفع أو بيانات البطاقة.')
      );
    }
    if (host.contains('forms.gle') ||
        p.contains('/forms/') ||
        has(['survey', 'form'])) {
      return (
        t('Form', 'استمارة'),
        t('Will ask you to fill in a form.', 'سيطلب منك تعبئة استمارة.')
      );
    }
    if (has(['/product', '/item', '/dp/', '/p/', '/shop'])) {
      return (
        t('Product page', 'صفحة منتج'),
        t('Shows a product for sale.', 'يعرض منتجًا للبيع.')
      );
    }
    if (const [
      'facebook.com',
      'instagram.com',
      'x.com',
      'twitter.com',
      'tiktok.com',
      't.me',
      'telegram.org',
      'linkedin.com',
      'snapchat.com'
    ].any((d) => host == d || host.endsWith('.$d'))) {
      return (
        t('Social media post / profile', 'منشور أو حساب تواصل اجتماعي'),
        t('Opens a social media post or profile.',
            'يفتح منشورًا أو حسابًا على منصة تواصل.')
      );
    }
    if (host == 'wa.me' || host.contains('whatsapp')) {
      return (
        t('WhatsApp chat', 'محادثة واتساب'),
        t('Opens a WhatsApp chat.', 'يفتح محادثة واتساب.')
      );
    }
    if (RegExp(r'/20\d\d/|/news/|/article').hasMatch(p)) {
      return (
        t('News article', 'مقال إخباري'),
        t('Shows an article.', 'يعرض مقالًا.')
      );
    }
    if (p.isEmpty || p == '/') {
      return (
        t('Website home page', 'الصفحة الرئيسية لموقع'),
        meta.title != null
            ? t('Home page: "${meta.title}".',
                'الصفحة الرئيسية: "${meta.title}".')
            : t('Opens the site\'s home page.', 'يفتح الصفحة الرئيسية للموقع.')
      );
    }
    return (
      t('Web page', 'صفحة ويب'),
      meta.title != null
          ? t('Page titled "${meta.title}".', 'صفحة بعنوان "${meta.title}".')
          : t('Opens a regular web page.', 'يفتح صفحة ويب عادية.')
    );
  }

  /// eTLD+1, with common two-part suffixes (co.uk, com.iq, edu.iq ...).
  static String _registrable(String host) {
    final parts = host.toLowerCase().split('.');
    // An IP address has no registrable domain: keep it whole.
    if (parts.length <= 2 ||
        host.contains(':') ||
        RegExp(r'^\d{1,3}(\.\d{1,3}){3}$').hasMatch(host)) {
      return host.toLowerCase();
    }
    final sld = parts[parts.length - 2];
    final twoPart = sld.length <= 3 &&
        const {'co', 'com', 'net', 'org', 'edu', 'gov', 'ac'}.contains(sld);
    return parts.sublist(parts.length - (twoPart ? 3 : 2)).join('.');
  }

  /// Typosquat: edit distance 1-2 from the brand, or digit swaps (paypa1).
  static bool _isTypo(String label, String brand) {
    if (label == brand || brand.length < 5) return false;
    final norm = label
        .replaceAll('0', 'o')
        .replaceAll('1', 'l')
        .replaceAll('3', 'e')
        .replaceAll('5', 's')
        .replaceAll('rn', 'm')
        .replaceAll('vv', 'w');
    if (norm == brand) return true;
    return (label.length - brand.length).abs() <= 2 &&
        _lev(label, brand) <= (brand.length >= 7 ? 2 : 1);
  }

  static int _lev(String a, String b) {
    var prev = List<int>.generate(b.length + 1, (i) => i);
    for (var i = 1; i <= a.length; i++) {
      final cur = [i, ...List.filled(b.length, 0)];
      for (var j = 1; j <= b.length; j++) {
        cur[j] = [
          prev[j] + 1,
          cur[j - 1] + 1,
          prev[j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1),
        ].reduce((x, y) => x < y ? x : y);
      }
      prev = cur;
    }
    return prev[b.length];
  }

  static String _cap(String s) => s[0].toUpperCase() + s.substring(1);
}

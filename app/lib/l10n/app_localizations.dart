import 'package:flutter/material.dart';

class AppLocalizations {
  AppLocalizations(this.locale);

  final Locale locale;

  static const supportedLocales = [
    Locale('ar'),
    Locale('en'),
  ];

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  bool get isArabic => locale.languageCode == 'ar';

  static final Map<String, Map<String, String>> _localizedValues = {
    'ar': {
      'appTitle': 'مدقق الروابط',
      'homeTab': 'الرئيسية',
      'historyTab': 'السجل',
      'settingsTab': 'الإعدادات',
      'heroTitle': 'افحص الرابط قبل أن تنقر عليه',
      'heroSubtitle':
          'اكشف الوجهة الحقيقية للروابط المختصرة وتوقع محتوى الصفحة قبل فتحها لحمايتك من الاحتيال.',
      'urlFieldLabel': 'الرابط المختصر أو المشبوه',
      'urlFieldHint': 'bit.ly/example',
      'paste': 'لصق',
      'scanLink': 'فحص الرابط',
      'scanning': 'جاري تتبع الرابط والتحليل...',
      'recentScans': 'آخر الفحوصات',
      'viewAll': 'عرض الكل',
      'noRecentScans': 'لا توجد روابط مفحوصة بعد. ابدأ بلصق أول رابط بالأعلى.',
      'emptyUrlError': 'يرجى إدخال الرابط أولًا',
      'invalidUrlError': 'يرجى إدخال رابط صحيح يبدأ بـ http:// أو https://',
      'clipboardEmpty': 'الحافظة فارغة',
      'scanErrorTitle': 'تعذر فحص الرابط',
      'hopUnreachable': 'لم يُفتح (تعذّر الوصول)',
      'hopPrivate': 'لم يُفتح (عنوان داخلي)',
      'resultTitle': 'نتيجة الفحص والتحليل',
      'safeLabel': 'آمن',
      'suspiciousLabel': 'مشبوه',
      'dangerousLabel': 'خطر',
      'safeSubtitle': 'لم يتم رصد مؤشرات احتيال واضحة على هذا الرابط.',
      'suspiciousSubtitle':
          'ينصح بالحذر والتحقق من الجهة المرسلة قبل متابعة الفتح.',
      'dangerousSubtitle':
          'تم رصد مؤشرات خطورة عالية! تجنب فتح هذا الرابط أو إدخال بياناتك.',
      'securityTitle': 'تحليل الأمان',
      'noAnalysisNote': 'لا يوجد تحليل لهذا الفحص.',
      'serverTitle': 'الخادم التجريبي (اختياري)',
      'serverHint': 'http://192.168.1.10:8080',
      'serverHelper':
          'عند إدخال عنوان الخادم، يقوم الخادم بتوسيع الرابط وفحصه فلا يتصل هاتفك بالرابط أبدًا. اتركه فارغًا ليتم الفحص على الهاتف نفسه. لا يحتاج أي مفتاح API.',
      'saveServer': 'حفظ',
      'serverSaved': 'تم حفظ عنوان الخادم',
      'expectedPageTitle': 'توقع الصفحة الوجهة',
      'expectedPageType': 'نوع الصفحة المتوقع',
      'expectedOwner': 'الجهة المالكة المتوقعة',
      'expectedBehavior': 'ماذا ستجد أو يُطلب منك عند الفتح',
      'finalUrlTitle': 'الرابط النهائي الكامل',
      'copyLink': 'نسخ الرابط',
      'openBrowser': 'فتح في المتصفح',
      'shareReport': 'مشاركة التقرير',
      'copiedMessage': 'تم نسخ الرابط إلى الحافظة',
      'openBrowserError': 'تعذر فتح الرابط في المتصفح الخارجي',
      'redirectChainTitle': 'مسار التحويلات',
      'hopsCount': 'عدد المراحل',
      'metadataTitle': 'معاينة البيانات الوصفية',
      'pageTitleLabel': 'عنوان الصفحة',
      'pageDescLabel': 'الوصف',
      'domainLabel': 'النطاق الأساسي',
      'sslLabel': 'حالة الأمان (SSL)',
      'contentTypeLabel': 'نوع المحتوى',
      'sslSecure': 'اتصال مشفر (HTTPS)',
      'sslInsecure': 'غير مشفر (HTTP)',
      'notAvailable': 'غير متوفر',
      'historyTitle': 'سجل الفحوصات',
      'searchHint': 'ابحث في السجل بالرابط أو النطاق...',
      'clearHistory': 'مسح السجل',
      'clearHistoryConfirmTitle': 'تأكيد مسح السجل',
      'clearHistoryConfirmBody':
          'هل أنت متأكد من رغبتك في حذف جميع عمليات الفحص المحفوظة؟',
      'cancel': 'إلغاء',
      'confirm': 'تأكيد',
      'historyCleared': 'تم مسح السجل بنجاح',
      'emptyHistory': 'سجل الفحوصات فارغ حاليًا.',
      'noSearchResults': 'لا توجد نتائج مطابقة لبحثك.',
      'settingsTitle': 'الإعدادات',
      'languageTitle': 'لغة التطبيق',
      'arabic': 'العربية',
      'english': 'English',
      'themeTitle': 'مظهر التطبيق',
      'lightMode': 'الوضع النهاري',
      'darkMode': 'الوضع الليلي',
      'dataManagementTitle': 'إدارة البيانات',
      'reportHeader': 'تقرير فحص الرابط - مدقق الروابط',
      'originalUrlLabel': 'الرابط الأصلي',
      'statusLabel': 'الحالة',
    },
    'en': {
      'appTitle': 'SafeLink',
      'homeTab': 'Home',
      'historyTab': 'History',
      'settingsTab': 'Settings',
      'heroTitle': 'Inspect links before you click',
      'heroSubtitle':
          'Reveal the true destination of shortened URLs and predict the landing page to stay safe from phishing.',
      'urlFieldLabel': 'Shortened or suspicious URL',
      'urlFieldHint': 'bit.ly/example',
      'paste': 'Paste',
      'scanLink': 'Scan Link',
      'scanning': 'Tracing redirects & analyzing...',
      'recentScans': 'Recent Scans',
      'viewAll': 'View All',
      'noRecentScans':
          'No scanned links yet. Paste your first link above to get started.',
      'emptyUrlError': 'Please enter a URL first',
      'invalidUrlError':
          'Please enter a valid URL starting with http:// or https://',
      'clipboardEmpty': 'Clipboard is empty',
      'scanErrorTitle': 'Unable to scan URL',
      'hopUnreachable': 'Not opened (unreachable)',
      'hopPrivate': 'Not opened (private address)',
      'resultTitle': 'Scan Result',
      'safeLabel': 'Safe',
      'suspiciousLabel': 'Suspicious',
      'dangerousLabel': 'Dangerous',
      'safeSubtitle': 'No obvious phishing or malware indicators detected.',
      'suspiciousSubtitle':
          'Proceed with caution and verify the sender before opening.',
      'dangerousSubtitle':
          'High risk indicators detected! Avoid opening this link or entering credentials.',
      'securityTitle': 'Security Analysis',
      'noAnalysisNote': 'No analysis for this scan.',
      'serverTitle': 'Test Server (optional)',
      'serverHint': 'http://192.168.1.10:8080',
      'serverHelper':
          'With a server address set, the server expands and checks the link, so your phone never contacts it. Leave empty to check on the phone itself. No API key needed.',
      'saveServer': 'Save',
      'serverSaved': 'Server address saved',
      'expectedPageTitle': 'Expected Page',
      'expectedPageType': 'Predicted Page Type',
      'expectedOwner': 'Expected Owner / Brand',
      'expectedBehavior': 'What you will see or be asked to do',
      'finalUrlTitle': 'Final Destination URL',
      'copyLink': 'Copy Link',
      'openBrowser': 'Open in Browser',
      'shareReport': 'Share Report',
      'copiedMessage': 'Link copied to clipboard',
      'openBrowserError': 'Could not open URL in external browser',
      'redirectChainTitle': 'Redirect Chain',
      'hopsCount': 'Total hops',
      'metadataTitle': 'Metadata Preview',
      'pageTitleLabel': 'Page Title',
      'pageDescLabel': 'Description',
      'domainLabel': 'Primary Domain',
      'sslLabel': 'SSL Status',
      'contentTypeLabel': 'Content Type',
      'sslSecure': 'Encrypted (HTTPS)',
      'sslInsecure': 'Unencrypted (HTTP)',
      'notAvailable': 'Not available',
      'historyTitle': 'Scan History',
      'searchHint': 'Search history by URL or domain...',
      'clearHistory': 'Clear History',
      'clearHistoryConfirmTitle': 'Clear Scan History',
      'clearHistoryConfirmBody':
          'Are you sure you want to delete all saved scan records?',
      'cancel': 'Cancel',
      'confirm': 'Confirm',
      'historyCleared': 'History cleared successfully',
      'emptyHistory': 'Your scan history is currently empty.',
      'noSearchResults': 'No matching results found.',
      'settingsTitle': 'Settings',
      'languageTitle': 'App Language',
      'arabic': 'العربية',
      'english': 'English',
      'themeTitle': 'Appearance',
      'lightMode': 'Light Mode',
      'darkMode': 'Dark Mode',
      'dataManagementTitle': 'Data Management',
      'reportHeader': 'URL Security Report - SafeLink',
      'originalUrlLabel': 'Original URL',
      'statusLabel': 'Status',
    },
  };

  String text(String key) {
    return _localizedValues[locale.languageCode]?[key] ??
        _localizedValues['en']![key] ??
        key;
  }
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) =>
      locale.languageCode == 'ar' || locale.languageCode == 'en';

  @override
  Future<AppLocalizations> load(Locale locale) async =>
      AppLocalizations(locale);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

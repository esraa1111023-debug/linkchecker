import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:url_unshortener/main.dart';
import 'package:url_unshortener/services/storage_service.dart';

void main() {
  testWidgets('App renders Arabic home screen and switches to English',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final storage = await StorageService.init();

    await tester.pumpWidget(UrlUnshortenerApp(storage: storage));
    await tester.pumpAndSettle();

    expect(find.text('كاشف الروابط الذكي'), findsOneWidget);
    expect(find.text('فحص الرابط'), findsOneWidget);

    await tester.tap(find.text('EN'));
    await tester.pumpAndSettle();

    expect(find.text('Smart URL Unshortener'), findsOneWidget);
    expect(find.text('Scan Link'), findsOneWidget);
  });

  testWidgets('Shows validation error when submitting empty URL',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final storage = await StorageService.init();

    await tester.pumpWidget(UrlUnshortenerApp(storage: storage));
    await tester.pumpAndSettle();

    await tester.tap(find.text('فحص الرابط'));
    await tester.pumpAndSettle();

    expect(find.text('يرجى إدخال الرابط أولًا'), findsOneWidget);
  });
}

import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:lumen_auth/l10n/app_localizations.dart';
import 'package:lumen_auth/src/app.dart';

void main() {
  test('resolves system locales to the closest translation', () {
    const hansInHongKong = Locale.fromSubtags(
      languageCode: 'zh',
      scriptCode: 'Hans',
      countryCode: 'HK',
    );
    const hant = Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant');
    for (final (system, expected) in const [
      (Locale('en', 'US'), Locale('en')),
      (Locale('en', 'GB'), Locale('en', 'GB')),
      (Locale('en', 'AU'), Locale('en')),
      (Locale('zh', 'CN'), Locale('zh')),
      (Locale('zh', 'TW'), Locale('zh', 'TW')),
      (Locale('zh', 'HK'), Locale('zh', 'TW')),
      (hansInHongKong, Locale('zh')),
      (hant, Locale('zh', 'TW')),
      (Locale('de'), Locale('en')),
    ]) {
      expect(
        resolveLocale([system], AppLocalizations.supportedLocales),
        expected,
        reason: '$system',
      );
    }
  });

  test('has a complete translation for every locale', () {
    Set<String> messages(String locale) {
      final file = File('lib/l10n/app_$locale.arb').readAsStringSync();
      final keys = (jsonDecode(file) as Map<String, Object?>).keys;
      return keys.where((key) => !key.startsWith('@')).toSet();
    }

    final template = messages('en');
    expect(messages('zh'), template);
    expect(messages('zh_TW'), template);
    // British English only overrides what differs from American English.
    expect(template, containsAll(messages('en_GB')));
  });
}

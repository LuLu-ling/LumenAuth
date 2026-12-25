import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_localizations.dart';
import 'state/preferences.dart';
import 'ui/home/home_screen.dart';
import 'ui/lock/lock_gate.dart';

const _brandColor = Color(0xFF4F5BD5);

class LumenAuthApp extends ConsumerWidget {
  const LumenAuthApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final useSystemColors = ref.watch(systemColorsProvider);
    return DynamicColorBuilder(
      builder: (systemScheme, _) {
        final seed = useSystemColors ? systemScheme?.primary : null;
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
          theme: _theme(seed, Brightness.light),
          darkTheme: _theme(seed, Brightness.dark),
          themeMode: ref.watch(themeModeProvider),
          locale: ref.watch(languageProvider).locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          localeListResolutionCallback: resolveLocale,
          builder: (context, child) => LockGate(child: child!),
          home: const HomeScreen(),
        );
      },
    );
  }

  ThemeData _theme(Color? seed, Brightness brightness) => ThemeData(
    colorScheme: ColorScheme.fromSeed(
      seedColor: seed ?? _brandColor,
      brightness: brightness,
    ),
  );
}

/// Picks the best supported locale for the user's [preferred] ones.
///
/// Flutter only matches `zh_TW` by its exact region. This also gives
/// Traditional Chinese to `zh_Hant`, Hong Kong and Macau.
Locale resolveLocale(List<Locale>? preferred, Iterable<Locale> supported) =>
    basicLocaleListResolution([
      for (final locale in preferred ?? const <Locale>[])
        locale.languageCode == 'zh' ? _resolveChinese(locale) : locale,
    ], supported);

Locale _resolveChinese(Locale locale) {
  final isTraditional = switch (locale.scriptCode) {
    null => const {'TW', 'HK', 'MO'}.contains(locale.countryCode),
    final script => script == 'Hant',
  };
  return isTraditional ? const Locale('zh', 'TW') : const Locale('zh');
}

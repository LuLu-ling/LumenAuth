import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Overridden at startup, once the preferences are loaded.
final preferencesProvider = Provider<SharedPreferencesWithCache>(
  (ref) => throw UnimplementedError(),
);

final themeModeProvider =
    NotifierProvider<EnumPreference<ThemeMode>, ThemeMode>(
      () => EnumPreference('theme_mode', ThemeMode.values),
    );

final languageProvider =
    NotifierProvider<EnumPreference<AppLanguage>, AppLanguage>(
      () => EnumPreference('language', AppLanguage.values),
    );

final systemColorsProvider = NotifierProvider<BoolPreference, bool>(
  () => BoolPreference('system_colors', fallback: true),
);

final hideCodesProvider = NotifierProvider<BoolPreference, bool>(
  () => BoolPreference('hide_codes', fallback: false),
);

final appLockEnabledProvider = NotifierProvider<BoolPreference, bool>(
  () => BoolPreference('app_lock', fallback: false),
);

/// The languages to choose from, each named in itself.
enum AppLanguage {
  system(null, null),
  enUS(Locale('en'), 'English (US)'),
  enGB(Locale('en', 'GB'), 'English (UK)'),
  zhCN(Locale('zh'), '简体中文'),
  zhTW(Locale('zh', 'TW'), '繁體中文');

  const AppLanguage(this.locale, this.nativeName);

  final Locale? locale;
  final String? nativeName;
}

/// A persisted choice between [_values], the first of which is the default.
class EnumPreference<T extends Enum> extends Notifier<T> {
  EnumPreference(this._key, this._values);

  final String _key;
  final List<T> _values;

  @override
  T build() {
    final name = ref.watch(preferencesProvider).getString(_key);
    return _values.asNameMap()[name] ?? _values.first;
  }

  Future<void> set(T value) {
    state = value;
    return ref.read(preferencesProvider).setString(_key, value.name);
  }
}

/// A persisted on/off switch.
class BoolPreference extends Notifier<bool> {
  BoolPreference(this._key, {required this.fallback});

  final String _key;
  final bool fallback;

  @override
  bool build() => ref.watch(preferencesProvider).getBool(_key) ?? fallback;

  Future<void> set(bool value) {
    state = value;
    return ref.read(preferencesProvider).setBool(_key, value);
  }
}

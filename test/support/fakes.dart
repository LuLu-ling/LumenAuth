import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumen_auth/src/app.dart';
import 'package:lumen_auth/src/otp/otp_account.dart';
import 'package:lumen_auth/src/security/device_auth.dart';
import 'package:lumen_auth/src/security/vault.dart';
import 'package:lumen_auth/src/state/accounts.dart';
import 'package:lumen_auth/src/state/app_lock.dart';
import 'package:lumen_auth/src/state/clock.dart';
import 'package:lumen_auth/src/state/preferences.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

/// The ASCII secret "12345678901234567890" of the RFC test vectors.
const rfcSecret = 'GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ';

OtpAccount account(
  String issuer, {
  String name = 'alice@example.com',
  OtpType type = OtpType.totp,
  int digits = 6,
  int period = 30,
  int counter = 0,
}) => OtpAccount(
  issuer: issuer,
  name: name,
  secret: rfcSecret,
  type: type,
  digits: digits,
  period: period,
  counter: counter,
);

class FakeVault implements Vault {
  FakeVault([this.accounts = const []]);

  List<OtpAccount> accounts;
  Exception? loadError;
  Exception? saveError;

  @override
  Future<List<OtpAccount>> load() async =>
      loadError == null ? accounts : throw loadError!;

  @override
  Future<void> save(List<OtpAccount> accounts) async {
    if (saveError case final error?) throw error;
    this.accounts = accounts;
  }

  @override
  Future<void> archive() async {
    loadError = null;
    accounts = const [];
  }
}

class FakeDeviceAuth implements DeviceAuth {
  bool succeeds = true;
  int prompts = 0;

  @override
  Future<bool> get isAvailable async => true;

  @override
  Future<bool> authenticate(String reason) async {
    prompts++;
    return succeeds;
  }
}

Future<SharedPreferencesWithCache> fakePreferences([
  Map<String, Object> values = const {},
]) {
  SharedPreferencesAsyncPlatform.instance =
      InMemorySharedPreferencesAsync.withData(values);
  return SharedPreferencesWithCache.create(
    cacheOptions: const SharedPreferencesWithCacheOptions(),
  );
}

/// Pumps the whole app with its clock stopped at [unixSeconds].
Future<void> pumpApp(
  WidgetTester tester, {
  FakeVault? vault,
  FakeDeviceAuth? deviceAuth,
  Map<String, Object> preferences = const {},
  int unixSeconds = 59,
  Size size = const Size(480, 800),
}) async {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = size;
  addTearDown(tester.view.reset);
  final loadedPreferences = await fakePreferences(preferences);
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        preferencesProvider.overrideWithValue(loadedPreferences),
        vaultProvider.overrideWithValue(vault ?? FakeVault()),
        deviceAuthProvider.overrideWithValue(deviceAuth ?? FakeDeviceAuth()),
        clockProvider.overrideWithBuild((_, _) => unixSeconds),
      ],
      child: const LumenAuthApp(),
    ),
  );
  await tester.pumpAndSettle();
}

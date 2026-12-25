import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'src/app.dart';
import 'src/security/vault.dart';
import 'src/state/accounts.dart';
import 'src/state/preferences.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final (preferences, directory) = await (
    SharedPreferencesWithCache.create(
      cacheOptions: const SharedPreferencesWithCacheOptions(),
    ),
    getApplicationSupportDirectory(),
  ).wait;

  // The login keychain works without a provisioning profile, unlike the data
  // protection keychain, so anyone can build and share the macOS app.
  const keychain = FlutterSecureStorage(
    mOptions: MacOsOptions(usesDataProtectionKeychain: false),
  );
  final vault = Vault(File(p.join(directory.path, 'vault.bin')), keychain);

  runApp(
    ProviderScope(
      // Failures are shown to the user, who decides whether to try again.
      retry: (_, _) => null,
      overrides: [
        preferencesProvider.overrideWithValue(preferences),
        vaultProvider.overrideWithValue(vault),
      ],
      child: const LumenAuthApp(),
    ),
  );
}

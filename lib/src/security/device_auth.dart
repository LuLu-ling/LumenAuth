import 'dart:io';

import 'package:local_auth/local_auth.dart';

/// Verifies the user with biometrics or the device's own screen lock.
class DeviceAuth {
  final _plugin = LocalAuthentication();

  /// Linux has no system-wide authentication prompt for apps to use.
  Future<bool> get isAvailable async =>
      !Platform.isLinux && await _plugin.isDeviceSupported();

  Future<bool> authenticate(String reason) async {
    try {
      return await _plugin.authenticate(
        localizedReason: reason,
        persistAcrossBackgrounding: true,
      );
    } on LocalAuthException catch (error) {
      // Removing the screen lock requires unlocking the device, so whoever did
      // that is trusted. Refusing would lock them out of their codes for good.
      return error.code == LocalAuthExceptionCode.noCredentialsSet;
    }
  }
}

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../security/device_auth.dart';
import 'preferences.dart';

final deviceAuthProvider = Provider((ref) => DeviceAuth());

final deviceAuthAvailableProvider = FutureProvider(
  (ref) => ref.watch(deviceAuthProvider).isAvailable,
);

/// Whether the app is currently locked.
final appLockProvider = NotifierProvider<AppLock, bool>(AppLock.new);

/// Locks the app at startup and whenever it leaves the screen, if enabled.
class AppLock extends Notifier<bool> {
  /// The system prompt itself can send the app to the background.
  bool _authenticating = false;

  /// Allows one automatic prompt per lock, so cancelling it doesn't loop.
  bool _shouldPrompt = true;

  bool get _enabled => ref.read(appLockEnabledProvider);

  @override
  bool build() {
    final listener = AppLifecycleListener(onHide: _onHide);
    ref.onDispose(listener.dispose);
    return _enabled;
  }

  void _onHide() {
    if (_authenticating || !_enabled) return;
    _shouldPrompt = true;
    state = true;
  }

  Future<void> unlock(String reason) async {
    _shouldPrompt = false;
    if (await _authenticate(reason)) state = false;
  }

  Future<void> unlockAutomatically(String reason) async {
    if (_shouldPrompt) await unlock(reason);
  }

  /// Turns the lock on or off once the user has proven they can unlock it.
  Future<bool> setEnabled(bool enabled, String reason) async {
    if (!await _authenticate(reason)) return false;
    await ref.read(appLockEnabledProvider.notifier).set(enabled);
    return true;
  }

  /// Asks for authentication before a sensitive action if the lock is enabled.
  Future<bool> confirm(String reason) async =>
      !_enabled || await _authenticate(reason);

  Future<bool> _authenticate(String reason) async {
    if (_authenticating) return false;
    _authenticating = true;
    try {
      return await ref.read(deviceAuthProvider).authenticate(reason);
    } finally {
      _authenticating = false;
    }
  }
}

import 'dart:convert';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../crypto/sealed_box.dart';
import '../otp/otp_account.dart';
import '../transfer/otpauth_uri.dart';

/// Persists accounts in an encrypted [_file] whose random key lives in the
/// operating system's keychain.
class Vault {
  Vault(this._file, this._keychain);

  static const _keyName = 'vault_key';

  final File _file;
  final FlutterSecureStorage _keychain;
  Future<void> _lastWrite = Future.value();

  /// Throws if the vault exists but can't be decrypted.
  Future<List<OtpAccount>> load() async {
    if (!await _file.exists()) return const [];
    final key = await _readKey();
    if (key == null) throw const UnsealException();
    final data = utf8.decode(await unseal(await _file.readAsBytes(), key));
    return decodeUriList(data);
  }

  /// Replaces the stored accounts. Concurrent calls are applied in order.
  Future<void> save(List<OtpAccount> accounts) {
    final write = _lastWrite.then((_) => _write(accounts));
    _lastWrite = write.catchError((_) {});
    return write;
  }

  /// Sets an unreadable vault aside, keeping it as a backup file.
  Future<void> archive() async {
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    await _file.rename('${_file.path}.$timestamp.bak');
  }

  Future<void> _write(List<OtpAccount> accounts) async {
    final key = await _readKey() ?? await _createKey();
    final sealed = await seal(utf8.encode(encodeUriList(accounts)), key);
    // Renaming is atomic, so a crash can't leave a half-written vault behind.
    final draft = File('${_file.path}.tmp');
    await draft.writeAsBytes(sealed, flush: true);
    await draft.rename(_file.path);
  }

  Future<List<int>?> _readKey() async {
    final key = await _keychain.read(key: _keyName);
    return key == null ? null : base64.decode(key);
  }

  Future<List<int>> _createKey() async {
    final key = randomBytes(32);
    await _keychain.write(key: _keyName, value: base64.encode(key));
    return key;
  }
}

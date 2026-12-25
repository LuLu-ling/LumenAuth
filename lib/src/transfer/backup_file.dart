import 'dart:convert';
import 'dart:isolate';

import 'package:cryptography/cryptography.dart';

import '../crypto/sealed_box.dart';
import '../otp/otp_account.dart';
import 'otpauth_uri.dart';

/// A password-protected account list, stored as JSON:
///
/// ```json
/// {"format": "lumenauth-backup", "version": 1, "salt": "…", "data": "…"}
/// ```
///
/// `data` is a sealed URI list whose key is derived from the password with
/// Argon2id. Version 1 fixes the derivation parameters, so a crafted file can't
/// demand excessive memory; stronger parameters call for a new version.
class BackupFile {
  const BackupFile._(this._salt, this._data);

  static const _format = 'lumenauth-backup';
  static const _version = 1;

  final List<int> _salt;
  final List<int> _data;

  static Future<BackupFile> encrypt(
    List<OtpAccount> accounts,
    String password,
  ) async {
    final salt = randomBytes(16);
    final key = await _deriveKey(password, salt);
    return BackupFile._(
      salt,
      await seal(utf8.encode(encodeUriList(accounts)), key),
    );
  }

  /// Throws a [FormatException] if [text] is not a supported backup.
  static BackupFile parse(String text) {
    if (jsonDecode(text) case {
      'format': _format,
      'version': _version,
      'salt': final String salt,
      'data': final String data,
    }) {
      return BackupFile._(base64.decode(salt), base64.decode(data));
    }
    throw const FormatException('Unsupported backup file');
  }

  /// Throws an [UnsealException] if [password] is wrong.
  Future<List<OtpAccount>> decrypt(String password) async {
    final key = await _deriveKey(password, _salt);
    return decodeUriList(utf8.decode(await unseal(_data, key)));
  }

  String encode() => jsonEncode({
    'format': _format,
    'version': _version,
    'salt': base64.encode(_salt),
    'data': base64.encode(_data),
  });

  static Future<List<int>> _deriveKey(String password, List<int> salt) =>
      Isolate.run(() async {
        final kdf = Argon2id(
          memory: 19456, // KiB
          iterations: 2,
          parallelism: 1,
          hashLength: 32,
        );
        final key = await kdf.deriveKeyFromPassword(
          password: password,
          nonce: salt,
        );
        return key.extractBytes();
      });
}

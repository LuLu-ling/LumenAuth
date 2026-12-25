import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

/// Thrown when sealed data was tampered with or the key is wrong.
class UnsealException implements Exception {
  const UnsealException();
}

final _cipher = AesGcm.with256bits();

/// Encrypts and authenticates [data] with AES-256-GCM under a fresh nonce.
///
/// The result is `nonce (12) | ciphertext | tag (16)`.
Future<Uint8List> seal(List<int> data, List<int> key) async {
  final box = await _cipher.encrypt(data, secretKey: SecretKey(key));
  return box.concatenation();
}

/// Reverses [seal], or throws an [UnsealException].
Future<List<int>> unseal(List<int> sealed, List<int> key) async {
  final overhead = _cipher.nonceLength + _cipher.macAlgorithm.macLength;
  if (sealed.length < overhead) throw const UnsealException();
  final box = SecretBox.fromConcatenation(
    sealed,
    nonceLength: _cipher.nonceLength,
    macLength: _cipher.macAlgorithm.macLength,
  );
  try {
    return await _cipher.decrypt(box, secretKey: SecretKey(key));
  } on SecretBoxAuthenticationError {
    throw const UnsealException();
  }
}

/// Returns [length] cryptographically secure random bytes.
List<int> randomBytes(int length) => SecretKeyData.random(length: length).bytes;

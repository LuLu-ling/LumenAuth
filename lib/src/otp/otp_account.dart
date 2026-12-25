import 'dart:math' as math;

import 'package:crypto/crypto.dart' as crypto;
import 'package:flutter/foundation.dart';

import 'base32.dart';

enum OtpType { totp, hotp }

enum OtpAlgorithm {
  sha1('SHA1', crypto.sha1),
  sha256('SHA256', crypto.sha256),
  sha512('SHA512', crypto.sha512);

  const OtpAlgorithm(this.label, this.hash);

  final String label;
  final crypto.Hash hash;
}

/// A one-time password credential, able to generate its own codes.
@immutable
class OtpAccount {
  OtpAccount({
    required this.issuer,
    required this.name,
    required this.secret,
    this.type = OtpType.totp,
    this.algorithm = OtpAlgorithm.sha1,
    this.digits = 6,
    this.period = 30,
    this.counter = 0,
    Object? id,
  }) : id = id ?? Object();

  static const minDigits = 6;
  static const maxDigits = 8;
  static const maxPeriod = 86400;
  static const maxCounter = 0x7fffffff;

  /// Identifies the account across edits while the app runs. Never persisted.
  final Object id;

  final String issuer;
  final String name;

  /// Shared secret in canonical Base32; see [normalizeBase32].
  final String secret;

  final OtpType type;
  final OtpAlgorithm algorithm;
  final int digits;

  /// Lifetime of a [OtpType.totp] code in seconds.
  final int period;

  /// Moving factor of the current [OtpType.hotp] code.
  final int counter;

  String get title => issuer.isEmpty ? name : issuer;
  String get subtitle => issuer.isEmpty ? '' : name;

  /// Two accounts with equal credentials are duplicates of each other.
  Object get credential => (type, issuer, name, secret);

  bool matches(String query) {
    final needle = query.trim().toLowerCase();
    return issuer.toLowerCase().contains(needle) ||
        name.toLowerCase().contains(needle);
  }

  OtpAccount withNextCounter() => OtpAccount(
    id: id,
    issuer: issuer,
    name: name,
    secret: secret,
    type: type,
    algorithm: algorithm,
    digits: digits,
    period: period,
    counter: counter + 1,
  );

  int secondsLeftAt(int unixSeconds) => period - unixSeconds % period;

  /// The code valid at [unixSeconds] (RFC 6238), or for the current [counter]
  /// (RFC 4226) if this account is counter-based.
  String codeAt(int unixSeconds) {
    final movingFactor = switch (type) {
      OtpType.totp => unixSeconds ~/ period,
      OtpType.hotp => counter,
    };
    final message = ByteData(8)..setInt64(0, movingFactor);
    final mac = Uint8List.fromList(
      crypto.Hmac(
        algorithm.hash,
        decodeBase32(secret),
      ).convert(message.buffer.asUint8List()).bytes,
    );
    final truncated =
        ByteData.sublistView(mac).getUint32(mac.last & 0xf) & 0x7fffffff;
    return (truncated % math.pow(10, digits)).toString().padLeft(digits, '0');
  }
}

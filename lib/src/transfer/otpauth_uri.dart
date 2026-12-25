import 'dart:convert';

import '../otp/base32.dart';
import '../otp/otp_account.dart';

/// The `otpauth://` key URI format.
///
/// It is the app's only serialization of an account: the vault, backups,
/// plain-text exports and single-account QR codes all use it.
/// See https://github.com/google/google-authenticator/wiki/Key-Uri-Format
const otpauthScheme = 'otpauth';

String encodeOtpauthUri(OtpAccount account) {
  final OtpAccount(:issuer, :name) = account;
  // A colon separates issuer and name, so a bare name must not contain one.
  final label = issuer.isEmpty && !name.contains(':') ? name : '$issuer:$name';
  final parameters = {
    'secret': account.secret,
    if (issuer.isNotEmpty) 'issuer': issuer,
    'algorithm': account.algorithm.label,
    'digits': '${account.digits}',
    if (account.type == OtpType.totp) 'period': '${account.period}',
    if (account.type == OtpType.hotp) 'counter': '${account.counter}',
  };
  // Uri's own `queryParameters` writes spaces as `+`, which some apps keep.
  final query = parameters.entries
      .map((entry) => '${entry.key}=${Uri.encodeComponent(entry.value)}')
      .join('&');
  return '$otpauthScheme://${account.type.name}/'
      '${Uri.encodeComponent(label)}?$query';
}

/// Throws a [FormatException] if [text] is not a supported key URI.
OtpAccount decodeOtpauthUri(String text) {
  final uri = Uri.parse(text.trim());
  if (!uri.isScheme(otpauthScheme)) {
    throw const FormatException('Not an otpauth URI');
  }

  final String label;
  final Map<String, String> parameters;
  try {
    label = Uri.decodeComponent(uri.path.replaceFirst('/', ''));
    parameters = uri.queryParameters;
  } on ArgumentError {
    throw const FormatException('Malformed percent-encoding');
  }

  final (issuer, name) = _splitLabel(label, parameters['issuer']?.trim() ?? '');
  return OtpAccount(
    issuer: issuer,
    name: name,
    secret: normalizeBase32(parameters['secret'] ?? ''),
    type: _byName(OtpType.values, (type) => type.name, uri.host, null),
    algorithm: _byName(
      OtpAlgorithm.values,
      (algorithm) => algorithm.label,
      parameters['algorithm'],
      OtpAlgorithm.sha1,
    ),
    digits: _integer(
      parameters['digits'],
      fallback: 6,
      min: OtpAccount.minDigits,
      max: OtpAccount.maxDigits,
    ),
    period: _integer(
      parameters['period'],
      fallback: 30,
      min: 1,
      max: OtpAccount.maxPeriod,
    ),
    counter: _integer(
      parameters['counter'],
      fallback: 0,
      min: 0,
      max: OtpAccount.maxCounter,
    ),
  );
}

String encodeUriList(Iterable<OtpAccount> accounts) =>
    accounts.map(encodeOtpauthUri).join('\n');

/// Strict inverse of [encodeUriList]: throws rather than dropping an account.
List<OtpAccount> decodeUriList(String text) =>
    LineSplitter.split(text).map(decodeOtpauthUri).toList();

(String issuer, String name) _splitLabel(String label, String issuer) {
  if (issuer.isNotEmpty && label.startsWith('$issuer:')) {
    return (issuer, label.substring(issuer.length + 1).trim());
  }
  final colon = label.indexOf(':');
  final prefix = colon < 0 ? '' : label.substring(0, colon).trim();
  return (issuer.isEmpty ? prefix : issuer, label.substring(colon + 1).trim());
}

T _byName<T>(
  List<T> values,
  String Function(T) nameOf,
  String? name,
  T? fallback,
) {
  if (name == null && fallback != null) return fallback;
  return values.firstWhere(
    (value) => nameOf(value).toLowerCase() == name?.toLowerCase(),
    orElse: () => throw FormatException('Unsupported value', name),
  );
}

int _integer(
  String? text, {
  required int fallback,
  required int min,
  required int max,
}) {
  if (text == null) return fallback;
  final value = int.parse(text);
  if (value < min || value > max) {
    throw FormatException('Value out of range', text);
  }
  return value;
}

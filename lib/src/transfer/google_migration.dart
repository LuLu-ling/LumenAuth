import 'dart:convert';
import 'dart:math';

import 'package:protobuf/protobuf.dart';

import '../otp/base32.dart';
import '../otp/otp_account.dart';

/// Google Authenticator's "Transfer accounts" QR code format: a Base64
/// protobuf message with the schema
///
/// ```proto
/// message Payload {
///   repeated Account accounts = 1;
///   int32 version = 2;
///   int32 batch_size = 3;
///   int32 batch_index = 4;
///   int32 batch_id = 5;
/// }
/// message Account {
///   bytes secret = 1;
///   string name = 2;
///   string issuer = 3;
///   int32 algorithm = 4; // 1: SHA1, 2: SHA256, 3: SHA512, 4: MD5
///   int32 digits = 5;    // 1: six, 2: eight
///   int32 type = 6;      // 1: HOTP, 2: TOTP
///   int64 counter = 7;
/// }
/// ```
const migrationScheme = 'otpauth-migration';

/// Google Authenticator puts at most this many accounts into one QR code.
const _batchSize = 10;

/// Whether the format can represent [account] without changing its codes.
bool isMigratable(OtpAccount account) =>
    account.digits != 7 &&
    (account.type == OtpType.hotp || account.period == 30);

/// Encodes [accounts], which must all be [isMigratable], as one URI per QR code.
List<String> encodeMigrationUris(List<OtpAccount> accounts) {
  final batchCount = (accounts.length / _batchSize).ceil();
  final batchId = Random().nextInt(1 << 31);
  return [
    for (var batch = 0; batch < batchCount; batch++)
      _encodeBatch(
        accounts.skip(batch * _batchSize).take(_batchSize),
        batch,
        batchCount,
        batchId,
      ),
  ];
}

/// Returns the accounts in [uri] and the number of unsupported entries.
///
/// Throws a [FormatException] if the payload itself is unreadable.
({List<OtpAccount> accounts, int unsupported}) decodeMigrationUri(String uri) {
  // An unescaped `+` in the Base64 text has been decoded to a space.
  final data = Uri.parse(uri.trim()).queryParameters['data']
      ?.replaceAll(' ', '+');
  if (data == null) throw const FormatException('Missing migration data');

  final accounts = <OtpAccount>[];
  var unsupported = 0;
  try {
    final reader = CodedBufferReader(base64.decode(base64.normalize(data)));
    for (var tag = reader.readTag(); tag != 0; tag = reader.readTag()) {
      if (getTagFieldNumber(tag) != 1) {
        reader.skipField(tag);
        continue;
      }
      final entry = reader.readBytes();
      try {
        accounts.add(_decodeAccount(entry));
      } on FormatException {
        unsupported++;
      }
    }
  } on InvalidProtocolBufferException catch (error) {
    throw FormatException('Damaged migration data: ${error.message}');
  }
  return (accounts: accounts, unsupported: unsupported);
}

String _encodeBatch(
  Iterable<OtpAccount> accounts,
  int index,
  int count,
  int id,
) {
  final writer = CodedBufferWriter();
  for (final account in accounts) {
    writer.writeField(1, PbFieldType.OY, _encodeAccount(account));
  }
  writer
    ..writeField(2, PbFieldType.O3, 1)
    ..writeField(3, PbFieldType.O3, count)
    ..writeField(4, PbFieldType.O3, index)
    ..writeField(5, PbFieldType.O3, id);
  final data = Uri.encodeComponent(base64.encode(writer.toBuffer()));
  return '$migrationScheme://offline?data=$data';
}

List<int> _encodeAccount(OtpAccount account) {
  final writer = CodedBufferWriter()
    ..writeField(1, PbFieldType.OY, decodeBase32(account.secret))
    ..writeField(2, PbFieldType.OS, account.name)
    ..writeField(3, PbFieldType.OS, account.issuer)
    ..writeField(4, PbFieldType.O3, account.algorithm.index + 1)
    ..writeField(5, PbFieldType.O3, account.digits == 8 ? 2 : 1)
    ..writeField(6, PbFieldType.O3, account.type == OtpType.hotp ? 1 : 2)
    ..writeField(7, PbFieldType.O3, account.counter);
  return writer.toBuffer();
}

OtpAccount _decodeAccount(List<int> bytes) {
  final reader = CodedBufferReader(bytes);
  var secret = const <int>[];
  var name = '';
  var issuer = '';
  var algorithm = 0;
  var digits = 0;
  var type = 0;
  var counter = 0;
  for (var tag = reader.readTag(); tag != 0; tag = reader.readTag()) {
    switch (getTagFieldNumber(tag)) {
      case 1:
        secret = reader.readBytes();
      case 2:
        name = reader.readString();
      case 3:
        issuer = reader.readString();
      case 4:
        algorithm = reader.readInt32();
      case 5:
        digits = reader.readInt32();
      case 6:
        type = reader.readInt32();
      case 7:
        counter = reader.readInt64().toInt();
      default:
        reader.skipField(tag);
    }
  }
  if (counter < 0 || counter > OtpAccount.maxCounter) {
    throw FormatException('Unsupported counter $counter');
  }
  return OtpAccount(
    issuer: issuer.trim(),
    name:
        (issuer.isNotEmpty && name.startsWith('$issuer:')
                ? name.substring(issuer.length + 1)
                : name)
            .trim(),
    secret: normalizeBase32(encodeBase32(secret)),
    // Zero means "unspecified", for which the usual defaults apply.
    algorithm: switch (algorithm) {
      0 || 1 => OtpAlgorithm.sha1,
      2 => OtpAlgorithm.sha256,
      3 => OtpAlgorithm.sha512,
      _ => throw FormatException('Unsupported algorithm $algorithm'),
    },
    digits: switch (digits) {
      0 || 1 => 6,
      2 => 8,
      _ => throw FormatException('Unsupported digit count $digits'),
    },
    type: switch (type) {
      0 || 2 => OtpType.totp,
      1 => OtpType.hotp,
      _ => throw FormatException('Unsupported type $type'),
    },
    counter: counter,
  );
}

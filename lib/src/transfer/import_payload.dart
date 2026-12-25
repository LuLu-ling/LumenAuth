import 'dart:convert';

import '../otp/otp_account.dart';
import 'backup_file.dart';
import 'google_migration.dart';
import 'otpauth_uri.dart';

/// What a QR code, a file or the clipboard turned out to contain.
sealed class ImportPayload {
  const ImportPayload();

  /// Detects the format of [text].
  ///
  /// Throws a [FormatException] if there is no account in it.
  factory ImportPayload.parse(String text) {
    // Some editors prepend a byte order mark.
    final content = text.replaceFirst('\uFEFF', '').trim();
    return content.startsWith('{')
        ? EncryptedPayload(BackupFile.parse(content))
        : _parseUris(content);
  }
}

final class PlainPayload extends ImportPayload {
  const PlainPayload(this.accounts, {this.unsupported = 0});

  final List<OtpAccount> accounts;

  /// The number of entries that could not be read.
  final int unsupported;
}

final class EncryptedPayload extends ImportPayload {
  const EncryptedPayload(this.backup);

  final BackupFile backup;
}

PlainPayload _parseUris(String content) {
  final accounts = <OtpAccount>[];
  var unsupported = 0;
  for (final line in LineSplitter.split(content)) {
    if (line.trim().isEmpty) continue;
    try {
      if (line.trimLeft().startsWith('$migrationScheme:')) {
        final batch = decodeMigrationUri(line);
        accounts.addAll(batch.accounts);
        unsupported += batch.unsupported;
      } else {
        accounts.add(decodeOtpauthUri(line));
      }
    } on FormatException {
      unsupported++;
    }
  }
  if (accounts.isEmpty) throw const FormatException('No accounts found');
  return PlainPayload(accounts, unsupported: unsupported);
}

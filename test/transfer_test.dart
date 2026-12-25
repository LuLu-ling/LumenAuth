import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:lumen_auth/src/otp/otp_account.dart';
import 'package:lumen_auth/src/crypto/sealed_box.dart';
import 'package:lumen_auth/src/transfer/backup_file.dart';
import 'package:lumen_auth/src/transfer/google_migration.dart';
import 'package:lumen_auth/src/transfer/import_payload.dart';
import 'package:lumen_auth/src/transfer/otpauth_uri.dart';

import 'support/fakes.dart';

void main() {
  /// Accounts whose text is likely to break an encoder.
  final trickyAccounts = [
    account('Acme'),
    account('', name: 'alice'),
    account('Acme', name: ''),
    account('', name: 'a:b'),
    account('A:B', name: 'c:d'),
    account('Größe & Co / 100% +1?#', name: 'ålice+tag@例え.jp'),
    account('微软', name: '用户', digits: 8, period: 60),
    account('Counter', type: OtpType.hotp, counter: 42),
  ];

  group('otpauth URI', () {
    test('survives a round trip', () {
      for (final original in trickyAccounts) {
        final decoded = decodeOtpauthUri(encodeOtpauthUri(original));
        expect(decoded.credential, original.credential);
        expect(encodeOtpauthUri(decoded), encodeOtpauthUri(original));
      }
    });

    test('applies the defaults of the specification', () {
      final decoded = decodeOtpauthUri(
        'otpauth://totp/Example:alice@google.com?secret=JBSWY3DPEHPK3PXP',
      );
      expect(decoded.issuer, 'Example');
      expect(decoded.name, 'alice@google.com');
      expect(decoded.algorithm, OtpAlgorithm.sha1);
      expect((decoded.digits, decoded.period), (6, 30));
    });

    test('accepts common variations', () {
      final decoded = decodeOtpauthUri(
        'otpauth://TOTP/Big%20Corp%3A%20bob?issuer=Big+Corp&algorithm=sha256'
        '&secret=jbsw%20y3dp%20ehpk%203pxp',
      );
      expect((decoded.issuer, decoded.name), ('Big Corp', 'bob'));
      expect(decoded.algorithm, OtpAlgorithm.sha256);
      expect(decoded.secret, 'JBSWY3DPEHPK3PXP');
    });

    test('rejects anything it cannot represent', () {
      const secret = 'secret=JBSWY3DPEHPK3PXP';
      for (final uri in [
        '',
        'hello',
        'https://totp/a?$secret',
        'otpauth://totp/a',
        'otpauth://totp/a?secret=!',
        'otpauth://yaotp/a?$secret',
        'otpauth://totp/a?$secret&algorithm=MD5',
        'otpauth://totp/a?$secret&digits=99',
        'otpauth://totp/a?$secret&period=0',
        'otpauth://totp/a?$secret&period=x',
        'otpauth://hotp/a?$secret&counter=-1',
        'otpauth://totp/%FF?$secret',
      ]) {
        expect(() => decodeOtpauthUri(uri), throwsFormatException, reason: uri);
      }
    });
  });

  group('Google Authenticator migration', () {
    test('reads a code from another implementation', () {
      // The sample of https://github.com/dim13/otpauth
      final result = decodeMigrationUri(
        'otpauth-migration://offline?data=CjEKCkhlbGxvId6tvu8SGEV4YW1wbGU6'
        'YWxpY2VAZ29vZ2xlLmNvbRoHRXhhbXBsZTAC',
      );
      final decoded = result.accounts.single;
      expect(decoded.issuer, 'Example');
      expect(decoded.name, 'alice@google.com');
      expect(decoded.secret, 'JBSWY3DPEHPK3PXP');
      expect(decoded.type, OtpType.totp);
      expect(result.unsupported, 0);
    });

    test('splits accounts into batches without losing any', () {
      final accounts = [
        ...trickyAccounts.where(isMigratable),
        for (var i = 0; i < 20; i++) account('Service $i'),
      ];
      final uris = encodeMigrationUris(accounts);
      expect(uris, hasLength((accounts.length / 10).ceil()));
      expect(
        uris
            .expand((uri) => decodeMigrationUri(uri).accounts)
            .map(encodeOtpauthUri),
        accounts.map(encodeOtpauthUri),
      );
    });

    test('excludes accounts whose codes would change', () {
      expect(isMigratable(account('A', period: 60)), isFalse);
      expect(isMigratable(account('A', digits: 7)), isFalse);
      expect(isMigratable(account('A', type: OtpType.hotp)), isTrue);
    });

    test('counts unsupported entries and rejects damaged data', () {
      // One account with the MD5 algorithm.
      final md5 = base64.encode([10, 5, 10, 1, 65, 32, 4]);
      final result = decodeMigrationUri(
        'otpauth-migration://offline?data=$md5',
      );
      expect(result.accounts, isEmpty);
      expect(result.unsupported, 1);
      for (final data in ['', '?data=%%%', '?data=CjEK']) {
        expect(
          () => decodeMigrationUri('otpauth-migration://offline$data'),
          throwsFormatException,
        );
      }
    });
  });

  group('Encrypted backup', () {
    test('restores the accounts with the right password only', () async {
      final backup = await BackupFile.encrypt(trickyAccounts, 'pässword');
      final text = backup.encode();
      expect(text, isNot(contains(rfcSecret)));

      final parsed = BackupFile.parse(text);
      final [restored, rejected] = await Future.wait([
        parsed.decrypt('pässword').then<Object>(encodeUriList),
        parsed.decrypt('password').then<Object>((_) => '', onError: (e) => e),
      ]);
      expect(restored, encodeUriList(trickyAccounts));
      expect(rejected, isA<UnsealException>());
    });

    test('rejects other JSON files', () {
      for (final text in [
        '{',
        '{}',
        '{"format":"lumenauth-backup","version":2,"salt":"","data":""}',
        '{"format":"lumenauth-backup","version":1,"salt":"*","data":""}',
      ]) {
        expect(() => BackupFile.parse(text), throwsFormatException);
      }
    });
  });

  group('Import detection', () {
    test('reads mixed lines and counts the unreadable ones', () {
      final payload = ImportPayload.parse(
        '\uFEFF${encodeOtpauthUri(account('A'))}\r\n\r\nnonsense\r\n'
        '${encodeMigrationUris([account('B'), account('C')]).single}\r\n',
      );
      payload as PlainPayload;
      expect(payload.accounts.map((it) => it.issuer), ['A', 'B', 'C']);
      expect(payload.unsupported, 1);
    });

    test('rejects text without accounts', () {
      expect(() => ImportPayload.parse('https://a.b'), throwsFormatException);
    });
  });
}

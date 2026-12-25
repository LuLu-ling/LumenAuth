import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:lumen_auth/src/otp/base32.dart';
import 'package:lumen_auth/src/otp/otp_account.dart';

import 'support/fakes.dart';

void main() {
  group('Base32', () {
    test('encodes and decodes the RFC 4648 vectors', () {
      const vectors = {
        'f': 'MY',
        'fo': 'MZXQ',
        'foo': 'MZXW6',
        'foob': 'MZXW6YQ',
        'fooba': 'MZXW6YTB',
        'foobar': 'MZXW6YTBOI',
      };
      vectors.forEach((text, encoded) {
        expect(encodeBase32(utf8.encode(text)), encoded);
        expect(utf8.decode(decodeBase32(encoded)), text);
      });
    });

    test('normalizes case, separators and padding', () {
      expect(normalizeBase32(' mzxw 6ytb-oi====== '), 'MZXW6YTBOI');
    });

    test('rejects empty and invalid keys without echoing them', () {
      for (final key in ['', '  ', 'A', 'MZXW1', '密钥']) {
        expect(
          () => normalizeBase32(key),
          throwsA(
            isFormatException.having((it) => it.source, 'source', isNull),
          ),
        );
      }
    });
  });

  test('generates the RFC 4226 HOTP codes', () {
    const codes = [
      '755224', '287082', '359152', '969429', '338314', //
      '254676', '287922', '162583', '399871', '520489',
    ];
    var hotp = account('RFC', type: OtpType.hotp);
    for (final code in codes) {
      expect(hotp.codeAt(0), code);
      hotp = hotp.withNextCounter();
    }
  });

  test('generates the RFC 6238 TOTP codes', () {
    const seed = '1234567890';
    final vectors = {
      (OtpAlgorithm.sha1, 20): {
        59: '94287082',
        1111111109: '07081804',
        1234567890: '89005924',
        20000000000: '65353130',
      },
      (OtpAlgorithm.sha256, 32): {
        59: '46119246',
        1111111109: '68084774',
        1234567890: '91819424',
        20000000000: '77737706',
      },
      (OtpAlgorithm.sha512, 64): {
        59: '90693936',
        1111111109: '25091201',
        1234567890: '93441116',
        20000000000: '47863826',
      },
    };
    vectors.forEach((parameters, codes) {
      final (algorithm, keyLength) = parameters;
      final totp = OtpAccount(
        issuer: 'RFC',
        name: '',
        secret: encodeBase32(ascii.encode((seed * 7).substring(0, keyLength))),
        algorithm: algorithm,
        digits: 8,
      );
      codes.forEach((time, code) => expect(totp.codeAt(time), code));
    });
  });

  test('counts down to the next code', () {
    final totp = account('Test');
    expect(totp.secondsLeftAt(0), 30);
    expect(totp.secondsLeftAt(29), 1);
    expect(totp.codeAt(29), totp.codeAt(0));
    expect(totp.codeAt(30), isNot(totp.codeAt(0)));
  });
}

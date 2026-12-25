import 'dart:typed_data';

const _alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567';
final _separators = RegExp(r'[\s\-=]');

/// Returns [input] as canonical Base32: upper case, without padding or the
/// separators people use to make keys readable.
///
/// Throws a [FormatException] if the key is empty or not valid Base32.
String normalizeBase32(String input) {
  final canonical = input.replaceAll(_separators, '').toUpperCase();
  if (decodeBase32(canonical).isEmpty) {
    throw const FormatException('Empty Base32 key');
  }
  return canonical;
}

/// Decodes canonical, unpadded Base32 (RFC 4648).
Uint8List decodeBase32(String input) {
  final bytes = BytesBuilder(copy: false);
  var buffer = 0;
  var bits = 0;
  for (var i = 0; i < input.length; i++) {
    final value = _alphabet.indexOf(input[i]);
    if (value < 0) throw const FormatException('Invalid Base32 character');
    buffer = (buffer << 5 | value) & 0xfff;
    bits += 5;
    if (bits >= 8) {
      bits -= 8;
      bytes.addByte(buffer >> bits & 0xff);
    }
  }
  return bytes.takeBytes();
}

/// Encodes [bytes] as unpadded Base32 (RFC 4648).
String encodeBase32(List<int> bytes) {
  final output = StringBuffer();
  var buffer = 0;
  var bits = 0;
  for (final byte in bytes) {
    buffer = (buffer << 8 | byte) & 0xfff;
    bits += 8;
    while (bits >= 5) {
      bits -= 5;
      output.write(_alphabet[buffer >> bits & 0x1f]);
    }
  }
  if (bits > 0) output.write(_alphabet[buffer << (5 - bits) & 0x1f]);
  return output.toString();
}

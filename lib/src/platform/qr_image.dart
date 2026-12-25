import 'dart:isolate';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:zxing2/qrcode.dart';

/// Returns the text of the QR code in an encoded image, or null if there is
/// none or the image can't be read.
Future<String?> readQrImage(Uint8List bytes) async {
  final ui.Image image;
  try {
    final codec = await ui.instantiateImageCodec(bytes);
    image = (await codec.getNextFrame()).image;
    codec.dispose();
  } on Exception {
    return null;
  }
  final (width, height) = (image.width, image.height);
  final pixels = await image.toByteData();
  image.dispose();
  if (pixels == null) return null;
  return _decodeInBackground(width, height, pixels.buffer.asUint8List());
}

// A separate function so the isolate's closure captures only sendable values.
Future<String?> _decodeInBackground(int width, int height, Uint8List rgba) =>
    Isolate.run(() => _decode(width, height, rgba));

String? _decode(int width, int height, Uint8List rgba) {
  final source = RGBLuminanceSource(width, height, _flatten(rgba));
  // Dark-mode screenshots often contain inverted codes.
  for (final candidate in [source, source.invert()]) {
    for (final binarizer in [
      HybridBinarizer(candidate),
      GlobalHistogramBinarizer(candidate),
    ]) {
      try {
        return QRCodeReader().decode(BinaryBitmap(binarizer)).text;
      } on ReaderException {
        continue;
      }
    }
  }
  return null;
}

/// Converts premultiplied RGBA to packed RGB on a white background, as the
/// quiet zone of a QR code is often transparent.
Int32List _flatten(Uint8List rgba) {
  final pixels = Int32List(rgba.length ~/ 4);
  for (var i = 0; i < pixels.length; i++) {
    final offset = i * 4;
    final white = 255 - rgba[offset + 3];
    pixels[i] =
        rgba[offset] + white << 16 |
        rgba[offset + 1] + white << 8 |
        rgba[offset + 2] + white;
  }
  return pixels;
}

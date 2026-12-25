import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:pasteboard/pasteboard.dart';

import 'qr_image.dart';

/// Whether the QR scanner supports this platform's camera.
final hasCameraScanner = Platform.isAndroid || Platform.isMacOS;

/// Account lists are tiny; anything larger is the wrong file.
const _maxTextFileSize = 4 << 20;

/// Lets the user pick a text file. Returns null if they cancel.
///
/// Throws a [FormatException] if the file isn't text.
Future<String?> openTextFile() async {
  // File type filters would hide valid files on platforms that go by MIME type.
  final file = await FilePicker.pickFile();
  if (file == null) return null;
  if ((await file.length() ?? 0) > _maxTextFileSize) {
    throw const FormatException('File too large');
  }
  return utf8.decode(await file.readAsBytes());
}

/// Lets the user pick an image. Returns null if they cancel.
Future<Uint8List?> openImageFile() async =>
    (await FilePicker.pickFile(type: FileType.image))?.readAsBytes();

/// Lets the user save a text file. Returns false if they cancel.
Future<bool> saveTextFile(
  String fileName,
  String content, {
  required String mimeType,
}) async {
  final uri = await FilePicker.saveFile(
    fileName: fileName,
    bytes: utf8.encode(content),
    mimeType: mimeType,
  );
  return uri != null;
}

/// Returns the text on the clipboard, or else the text of the QR code in the
/// image on it.
Future<String?> readClipboard() async {
  final text = (await Clipboard.getData(Clipboard.kTextPlain))?.text;
  if (text != null && text.trim().isNotEmpty) return text;
  final image = await Pasteboard.image;
  return image == null ? null : readQrImage(image);
}

Future<void> copyToClipboard(String text) =>
    Clipboard.setData(ClipboardData(text: text));

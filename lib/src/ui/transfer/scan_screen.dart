import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../common/context.dart';
import '../common/placeholder_view.dart';

/// Pops with the text of the first QR code the camera sees.
class ScanScreen extends StatefulWidget {
  const ScanScreen({super.key});

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> {
  final _camera = MobileScannerController(
    formats: const [BarcodeFormat.qrCode],
  );
  var _isDone = false;

  @override
  void dispose() {
    _camera.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    final text = capture.barcodes.firstOrNull?.rawValue;
    if (text == null || _isDone) return;
    _isDone = true;
    Navigator.pop(context, text);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(context.l10n.scanQrCode)),
    body: Column(
      children: [
        Expanded(
          child: MobileScanner(
            controller: _camera,
            onDetect: _onDetect,
            errorBuilder: (context, _) => PlaceholderView(
              icon: Icons.no_photography_outlined,
              title: context.l10n.cameraError,
            ),
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(context.l10n.scanHint),
          ),
        ),
      ],
    ),
  );
}

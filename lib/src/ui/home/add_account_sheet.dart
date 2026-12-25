import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../platform/qr_image.dart';
import '../../platform/system_io.dart';
import '../account/account_form_screen.dart';
import '../common/context.dart';
import '../common/feedback.dart';
import '../transfer/import_flow.dart';
import '../transfer/scan_screen.dart';

/// Lets the user choose how to add an account, then does so.
Future<void> showAddAccountSheet(BuildContext context, WidgetRef ref) async {
  final l10n = context.l10n;

  Future<void> scan() async {
    final text = await context.push<String>(const ScanScreen());
    if (text != null && context.mounted) await importText(context, ref, text);
  }

  Future<void> readImage() async {
    final image = await openImageFile();
    if (image == null) return;
    final text = await readQrImage(image);
    if (!context.mounted) return;
    if (text == null) return showMessage(context, l10n.noQrFound);
    await importText(context, ref, text);
  }

  Future<void> paste() async {
    final text = await readClipboard();
    if (!context.mounted) return;
    if (text == null) return showMessage(context, l10n.clipboardEmpty);
    await importText(context, ref, text);
  }

  Future<void> enterManually() => context.push(const AccountFormScreen());

  final action = await showModalBottomSheet<Future<void> Function()>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (context) {
      Widget option(
        IconData icon,
        String title,
        Future<void> Function() action, {
        String? hint,
      }) => ListTile(
        leading: Icon(icon),
        title: Text(title),
        subtitle: hint == null ? null : Text(hint),
        onTap: () => Navigator.pop(context, action),
      );

      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (hasCameraScanner)
                option(Icons.qr_code_scanner, l10n.scanQrCode, scan),
              option(Icons.image_outlined, l10n.readQrImage, readImage),
              option(
                Icons.content_paste,
                l10n.pasteClipboard,
                paste,
                hint: l10n.pasteClipboardHint,
              ),
              option(
                Icons.keyboard_outlined,
                l10n.enterManually,
                enterManually,
              ),
            ],
          ),
        ),
      );
    },
  );
  if (action != null && context.mounted) await guard(context, action);
}

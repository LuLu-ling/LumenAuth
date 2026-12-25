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

  Future<void> importFromFile() => importFile(context, ref);

  Future<void> enterManually() => context.push(const AccountFormScreen());

  final action = await showModalBottomSheet<Future<void> Function()>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (context) {
      final ThemeData(:colorScheme, :textTheme) = Theme.of(context);

      Widget option(
        IconData icon,
        String title,
        Future<void> Function() action, {
        String? hint,
        bool emphasized = false,
      }) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: Material(
          color: emphasized
              ? colorScheme.primaryContainer.withValues(alpha: 0.55)
              : colorScheme.surfaceContainerHigh.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(14),
          clipBehavior: Clip.antiAlias,
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 4,
            ),
            leading: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: emphasized
                    ? colorScheme.primary
                    : colorScheme.secondaryContainer,
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(
                icon,
                size: 20,
                color: emphasized
                    ? colorScheme.onPrimary
                    : colorScheme.onSecondaryContainer,
              ),
            ),
            title: Text(
              title,
              style: textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            subtitle: hint == null
                ? null
                : Text(
                    hint,
                    style: textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
            trailing: Icon(
              Icons.chevron_right_rounded,
              color: colorScheme.onSurfaceVariant,
            ),
            onTap: () => Navigator.pop(context, action),
          ),
        ),
      );

      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                child: Text(
                  l10n.addAccount,
                  style: textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (hasCameraScanner)
                option(
                  Icons.qr_code_scanner_rounded,
                  l10n.scanQrCode,
                  scan,
                  emphasized: true,
                ),
              option(Icons.image_outlined, l10n.readQrImage, readImage),
              option(
                Icons.content_paste_rounded,
                l10n.pasteClipboard,
                paste,
                hint: l10n.pasteClipboardHint,
              ),
              option(
                Icons.file_open_outlined,
                l10n.importFile,
                importFromFile,
                hint: l10n.importFileHint,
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

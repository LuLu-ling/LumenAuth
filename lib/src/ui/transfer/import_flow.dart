import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../otp/otp_account.dart';
import '../../platform/system_io.dart';
import '../../state/accounts.dart';
import '../../transfer/import_payload.dart';
import '../common/context.dart';
import '../common/feedback.dart';
import 'password_dialog.dart';

/// Lets the user pick a file and adds the accounts in it.
Future<void> importFile(BuildContext context, WidgetRef ref) async {
  final String? text;
  try {
    text = await openTextFile();
  } on FormatException {
    if (context.mounted) showMessage(context, context.l10n.unrecognizedFormat);
    return;
  }
  if (text != null && context.mounted) await importText(context, ref, text);
}

/// Adds the accounts in [text], asking for a password if it is encrypted, and
/// tells the user about the outcome.
Future<void> importText(
  BuildContext context,
  WidgetRef ref,
  String text,
) async {
  final l10n = context.l10n;
  final ImportPayload payload;
  try {
    payload = ImportPayload.parse(text);
  } on FormatException {
    return showMessage(context, l10n.unrecognizedFormat);
  }

  final (accounts, unsupported) = switch (payload) {
    PlainPayload(:final accounts, :final unsupported) => (
      accounts,
      unsupported,
    ),
    EncryptedPayload(:final backup) => (
      await showDialog<List<OtpAccount>>(
        context: context,
        builder: (_) => PasswordDialog(onSubmit: backup.decrypt),
      ),
      0,
    ),
  };
  if (accounts == null) return;

  final added = await ref.read(accountsProvider.notifier).addAll(accounts);
  final skipped = accounts.length - added + unsupported;
  if (!context.mounted) return;
  showMessage(
    context,
    [
      l10n.accountsAdded(added),
      if (skipped > 0) l10n.entriesSkipped(skipped),
    ].join('\n'),
  );
}

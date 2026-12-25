import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../otp/otp_account.dart';
import '../../platform/system_io.dart';
import '../../state/accounts.dart';
import '../../state/app_lock.dart';
import '../../transfer/backup_file.dart';
import '../../transfer/google_migration.dart';
import '../../transfer/otpauth_uri.dart';
import '../account/qr_codes_screen.dart';
import '../common/context.dart';
import '../common/feedback.dart';
import 'password_dialog.dart';

/// Asks for authentication before revealing a secret, if app lock is enabled.
Future<bool> confirmIdentity(BuildContext context, WidgetRef ref) => ref
    .read(appLockProvider.notifier)
    .confirm(context.l10n.authenticationReason);

Future<void> showAccountQrCode(
  BuildContext context,
  WidgetRef ref,
  OtpAccount account,
) async {
  if (!await confirmIdentity(context, ref) || !context.mounted) return;
  await context.push<void>(
    QrCodesScreen(title: account.title, codes: [encodeOtpauthUri(account)]),
  );
}

Future<void> exportEncrypted(BuildContext context, WidgetRef ref) async {
  final accounts = await _requestAccounts(context, ref);
  if (accounts == null || !context.mounted) return;
  final backup = await showDialog<BackupFile>(
    context: context,
    builder: (_) => PasswordDialog(
      isNew: true,
      onSubmit: (password) => BackupFile.encrypt(accounts, password),
    ),
  );
  if (backup == null || !context.mounted) return;
  await _save(context, 'json', 'application/json', backup.encode());
}

Future<void> exportPlainText(BuildContext context, WidgetRef ref) async {
  final l10n = context.l10n;
  final accounts = await _requestAccounts(context, ref);
  if (accounts == null || !context.mounted) return;
  final confirmed = await confirmAction(
    context,
    title: l10n.exportPlainWarning,
    message: l10n.exportPlainWarningHint,
    action: l10n.exportAction,
  );
  if (!confirmed || !context.mounted) return;
  await _save(context, 'txt', 'text/plain', encodeUriList(accounts));
}

Future<void> exportQrCodes(BuildContext context, WidgetRef ref) async {
  final l10n = context.l10n;
  final accounts = await _requestAccounts(context, ref);
  if (accounts == null || !context.mounted) return;
  final migratable = accounts.where(isMigratable).toList();
  final omitted = accounts.length - migratable.length;
  if (migratable.isEmpty) {
    return showMessage(context, l10n.transferOmitted(omitted));
  }
  await context.push<void>(
    QrCodesScreen(
      title: l10n.transferQr,
      codes: encodeMigrationUris(migratable),
      omitted: omitted,
    ),
  );
}

/// Returns the accounts to export, or null if there are none or the user
/// couldn't authenticate.
Future<List<OtpAccount>?> _requestAccounts(
  BuildContext context,
  WidgetRef ref,
) async {
  final accounts = ref.read(accountsProvider).requireValue;
  if (accounts.isEmpty) {
    showMessage(context, context.l10n.nothingToExport);
    return null;
  }
  return await confirmIdentity(context, ref) ? accounts : null;
}

Future<void> _save(
  BuildContext context,
  String extension,
  String mimeType,
  String content,
) async {
  final date = DateTime.now().toIso8601String().substring(0, 10);
  final isSaved = await saveTextFile(
    'lumenauth-$date.$extension',
    content,
    mimeType: mimeType,
  );
  if (isSaved && context.mounted) showMessage(context, context.l10n.exported);
}

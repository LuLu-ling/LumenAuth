import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../otp/otp_account.dart';
import '../../platform/system_io.dart';
import '../../state/accounts.dart';
import '../../state/clock.dart';
import '../../state/preferences.dart';
import '../account/account_form_screen.dart';
import '../common/context.dart';
import '../common/feedback.dart';
import '../transfer/export_flow.dart';

/// Shows an account's current code. Tapping it copies the code.
class AccountTile extends ConsumerStatefulWidget {
  const AccountTile(this.account, {super.key});

  final OtpAccount account;

  @override
  ConsumerState<AccountTile> createState() => _AccountTileState();
}

class _AccountTileState extends ConsumerState<AccountTile> {
  static const _revealDuration = Duration(seconds: 10);

  /// Runs while a hidden code is revealed.
  Timer? _reveal;

  OtpAccount get _account => widget.account;

  @override
  void dispose() {
    _reveal?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);
    final code = ref.watch(clockProvider.select(_account.codeAt));
    final isHidden = ref.watch(hideCodesProvider) && _reveal == null;
    return Card.filled(
      margin: const EdgeInsets.symmetric(vertical: 4),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _copy(code),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 4, 12),
          child: Row(
            children: [
              _Avatar(_account.title),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _account.title,
                      style: textTheme.titleMedium,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (_account.subtitle.isNotEmpty)
                      Text(
                        _account.subtitle,
                        style: textTheme.bodyMedium?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    Text(
                      _group(isHidden ? '•' * code.length : code),
                      semanticsLabel: isHidden
                          ? context.l10n.codeHidden
                          : code.split('').join(' '),
                      style: textTheme.headlineMedium?.copyWith(
                        color: colorScheme.primary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              switch (_account.type) {
                OtpType.totp => _Countdown(_account),
                OtpType.hotp => IconButton(
                  tooltip: context.l10n.nextCode,
                  onPressed: () => _replace(_account.withNextCounter()),
                  icon: const Icon(Icons.refresh),
                ),
              },
              _buildMenu(context),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMenu(BuildContext context) {
    PopupMenuItem<VoidCallback> item(
      IconData icon,
      String label,
      VoidCallback action,
    ) => PopupMenuItem(
      value: action,
      child: Row(spacing: 12, children: [Icon(icon), Text(label)]),
    );

    return PopupMenuButton<VoidCallback>(
      onSelected: (action) => action(),
      itemBuilder: (_) => [
        item(
          Icons.edit_outlined,
          context.l10n.edit,
          () => context.push(AccountFormScreen(account: _account)),
        ),
        item(
          Icons.qr_code,
          context.l10n.showQrCode,
          () => showAccountQrCode(context, ref, _account),
        ),
        item(
          Icons.delete_outline,
          MaterialLocalizations.of(context).deleteButtonTooltip,
          _delete,
        ),
      ],
    );
  }

  Future<void> _copy(String code) async {
    if (ref.read(hideCodesProvider)) {
      _reveal?.cancel();
      setState(() {
        _reveal = Timer(_revealDuration, () => setState(() => _reveal = null));
      });
    }
    await copyToClipboard(code);
    if (mounted) showMessage(context, context.l10n.codeCopied);
  }

  Future<void> _replace(OtpAccount account) => guard(
    context,
    () => ref.read(accountsProvider.notifier).replace(account),
  );

  Future<void> _delete() async {
    final confirmed = await confirmAction(
      context,
      title: context.l10n.deleteAccount(_account.title),
      message: context.l10n.deleteAccountHint,
      action: MaterialLocalizations.of(context).deleteButtonTooltip,
    );
    if (!confirmed || !mounted) return;
    await guard(
      context,
      () => ref.read(accountsProvider.notifier).remove(_account),
    );
  }

  /// Splits a code into two halves for readability.
  static String _group(String code) {
    final middle = code.length ~/ 2;
    return '${code.substring(0, middle)} ${code.substring(middle)}';
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final palette = [
      (colors.primaryContainer, colors.onPrimaryContainer),
      (colors.secondaryContainer, colors.onSecondaryContainer),
      (colors.tertiaryContainer, colors.onTertiaryContainer),
    ];
    final seed = title.runes.fold(0, (sum, rune) => sum + rune);
    final (background, foreground) = palette[seed % palette.length];
    return ExcludeSemantics(
      child: CircleAvatar(
        backgroundColor: background,
        foregroundColor: foreground,
        child: Text(title.characters.first.toUpperCase()),
      ),
    );
  }
}

class _Countdown extends ConsumerWidget {
  const _Countdown(this.account);

  static const _warningSeconds = 5;

  final OtpAccount account;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);
    final seconds = ref.watch(clockProvider.select(account.secondsLeftAt));
    final color = seconds <= _warningSeconds
        ? colorScheme.error
        : colorScheme.primary;
    return Semantics(
      label: context.l10n.secondsLeft(seconds),
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: 36,
        child: Stack(
          alignment: Alignment.center,
          fit: StackFit.expand,
          children: [
            CircularProgressIndicator(
              value: seconds / account.period,
              strokeWidth: 3,
              color: color,
              backgroundColor: colorScheme.surfaceContainerLow,
            ),
            Center(
              child: Text(
                '$seconds',
                style: textTheme.labelMedium?.copyWith(color: color),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

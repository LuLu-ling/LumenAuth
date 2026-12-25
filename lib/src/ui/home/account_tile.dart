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

class _AccountTileState extends ConsumerState<AccountTile>
    with SingleTickerProviderStateMixin {
  static const _revealDuration = Duration(seconds: 10);
  static const _copiedDuration = Duration(milliseconds: 1400);
  static const _warningSeconds = 5;

  /// Runs while a hidden code is revealed.
  Timer? _reveal;

  /// Runs briefly after copying to show inline confirmation on the tile.
  Timer? _copiedTimer;
  var _recentlyCopied = false;

  late final AnimationController _progressController = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 1),
  );
  Animation<double> _progressAnimation = const AlwaysStoppedAnimation(1);
  int? _lastSecondsLeft;

  OtpAccount get _account => widget.account;

  @override
  void initState() {
    super.initState();
    if (_account.type == OtpType.totp) {
      _syncProgress(
        _account.secondsLeftAt(ref.read(clockProvider)),
        isInitial: true,
      );
    }
  }

  @override
  void didUpdateWidget(AccountTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.account.type != _account.type ||
        oldWidget.account.period != _account.period) {
      _lastSecondsLeft = null;
      if (_account.type == OtpType.totp) {
        _syncProgress(
          _account.secondsLeftAt(ref.read(clockProvider)),
          isInitial: true,
        );
      } else {
        _progressController.stop();
      }
    }
  }

  void _syncProgress(int secondsLeft, {required bool isInitial}) {
    final period = _account.period;
    final startValue = (secondsLeft / period).clamp(0.0, 1.0);
    final endValue = ((secondsLeft - 1) / period).clamp(0.0, 1.0);

    if (isInitial) {
      _progressAnimation = Tween<double>(
        begin: startValue,
        end: endValue,
      ).animate(_progressController);
    } else if (_lastSecondsLeft == secondsLeft) {
      return;
    } else if (_lastSecondsLeft != null && secondsLeft > _lastSecondsLeft!) {
      // Smoothly refill on period rollover, then resume linear countdown.
      final current = _progressAnimation.value.clamp(0.0, 1.0);
      final refillTarget = ((secondsLeft - 0.22) / period).clamp(endValue, 1.0);
      _progressAnimation = TweenSequence<double>([
        TweenSequenceItem(
          tween: Tween(
            begin: current,
            end: refillTarget,
          ).chain(CurveTween(curve: Curves.easeOutCubic)),
          weight: 22,
        ),
        TweenSequenceItem(
          tween: Tween(begin: refillTarget, end: endValue),
          weight: 78,
        ),
      ]).animate(_progressController);
    } else if (_lastSecondsLeft != null &&
        _lastSecondsLeft! - secondsLeft == 1) {
      final current = _progressAnimation.value.clamp(endValue, 1.0);
      _progressAnimation = Tween<double>(
        begin: current,
        end: endValue,
      ).animate(_progressController);
    } else {
      _progressAnimation = Tween<double>(
        begin: startValue,
        end: endValue,
      ).animate(_progressController);
    }

    _lastSecondsLeft = secondsLeft;
    _progressController
      ..duration = const Duration(seconds: 1)
      ..forward(from: 0);
  }

  @override
  void dispose() {
    _reveal?.cancel();
    _copiedTimer?.cancel();
    _progressController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);
    if (_account.type == OtpType.totp) {
      ref.listen<int>(
        clockProvider.select(_account.secondsLeftAt),
        (_, next) => _syncProgress(next, isInitial: false),
      );
    }
    final code = ref.watch(clockProvider.select(_account.codeAt));
    final isHidden = ref.watch(hideCodesProvider) && _reveal == null;
    final secondsLeft = _account.type == OtpType.totp
        ? ref.watch(clockProvider.select(_account.secondsLeftAt))
        : null;
    final isExpiring = secondsLeft != null && secondsLeft <= _warningSeconds;

    final targetAccentColor = isExpiring
        ? colorScheme.error
        : colorScheme.primary;
    final codeColor = isHidden
        ? colorScheme.onSurfaceVariant
        : targetAccentColor;

    final cardBorderColor = _recentlyCopied
        ? colorScheme.primary.withValues(alpha: 0.7)
        : colorScheme.outlineVariant.withValues(alpha: 0.55);

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 5),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: cardBorderColor,
          width: _recentlyCopied ? 1.5 : 1,
        ),
      ),
      child: InkWell(
        onTap: () => _copy(code),
        child: TweenAnimationBuilder<Color?>(
          tween: ColorTween(end: targetAccentColor),
          duration: const Duration(milliseconds: 250),
          builder: (context, animatedAccent, _) {
            final accentColor = animatedAccent ?? targetAccentColor;
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 6, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          _Avatar(_account.title),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  _account.title,
                                  style: textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                if (_account.subtitle.isNotEmpty)
                                  Text(
                                    _account.subtitle,
                                    style: textTheme.bodySmall?.copyWith(
                                      color: colorScheme.onSurfaceVariant,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                              ],
                            ),
                          ),
                          _buildMenu(context),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Padding(
                        padding: const EdgeInsets.only(right: 10),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Expanded(
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Flexible(
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      alignment:
                                          AlignmentDirectional.centerStart,
                                      child: Text(
                                        _group(
                                          isHidden ? '•' * code.length : code,
                                        ),
                                        semanticsLabel: isHidden
                                            ? context.l10n.codeHidden
                                            : code.split('').join(' '),
                                        style: textTheme.headlineMedium
                                            ?.copyWith(
                                              color: isHidden
                                                  ? codeColor
                                                  : accentColor,
                                              fontWeight: FontWeight.w700,
                                              letterSpacing: isHidden
                                                  ? 3.0
                                                  : 1.5,
                                              fontFeatures: const [
                                                FontFeature.tabularFigures(),
                                              ],
                                            ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  ExcludeSemantics(
                                    child: AnimatedSwitcher(
                                      duration: const Duration(
                                        milliseconds: 180,
                                      ),
                                      child: _recentlyCopied
                                          ? Container(
                                              key: const ValueKey('copied'),
                                              padding: const EdgeInsets.all(4),
                                              decoration: BoxDecoration(
                                                color: colorScheme
                                                    .primaryContainer,
                                                shape: BoxShape.circle,
                                              ),
                                              child: Icon(
                                                Icons.check_rounded,
                                                size: 14,
                                                color: colorScheme
                                                    .onPrimaryContainer,
                                              ),
                                            )
                                          : Icon(
                                              key: ValueKey(
                                                isHidden ? 'hidden' : 'copy',
                                              ),
                                              isHidden
                                                  ? Icons.visibility_outlined
                                                  : Icons.copy_rounded,
                                              size: 16,
                                              color: colorScheme
                                                  .onSurfaceVariant
                                                  .withValues(alpha: 0.55),
                                            ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            switch (_account.type) {
                              OtpType.totp => AnimatedBuilder(
                                animation: _progressController,
                                builder: (_, _) => _Countdown(
                                  seconds: secondsLeft!,
                                  progress: _progressAnimation.value,
                                  color: accentColor,
                                ),
                              ),
                              OtpType.hotp => IconButton.filledTonal(
                                tooltip: context.l10n.nextCode,
                                visualDensity: VisualDensity.compact,
                                onPressed: () =>
                                    _replace(_account.withNextCounter()),
                                icon: const Icon(
                                  Icons.refresh_rounded,
                                  size: 20,
                                ),
                              ),
                            },
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                if (secondsLeft != null)
                  ExcludeSemantics(
                    child: AnimatedBuilder(
                      animation: _progressController,
                      builder: (_, _) => LinearProgressIndicator(
                        value: _progressAnimation.value,
                        minHeight: 3,
                        color: isExpiring
                            ? accentColor
                            : accentColor.withValues(alpha: 0.75),
                        backgroundColor: colorScheme.surfaceContainerHighest
                            .withValues(alpha: 0.4),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildMenu(BuildContext context) {
    final errorColor = Theme.of(context).colorScheme.error;

    PopupMenuItem<VoidCallback> item(
      IconData icon,
      String label,
      VoidCallback action, {
      Color? color,
    }) => PopupMenuItem(
      value: action,
      child: Row(
        spacing: 12,
        children: [
          Icon(icon, color: color, size: 20),
          Text(label, style: color == null ? null : TextStyle(color: color)),
        ],
      ),
    );

    return PopupMenuButton<VoidCallback>(
      icon: const Icon(Icons.more_vert_rounded, size: 20),
      style: IconButton.styleFrom(visualDensity: VisualDensity.compact),
      onSelected: (action) => action(),
      itemBuilder: (_) => [
        item(
          Icons.edit_outlined,
          context.l10n.edit,
          () => context.push(AccountFormScreen(account: _account)),
        ),
        item(
          Icons.qr_code_rounded,
          context.l10n.showQrCode,
          () => showAccountQrCode(context, ref, _account),
        ),
        const PopupMenuDivider(),
        item(
          Icons.delete_outline,
          MaterialLocalizations.of(context).deleteButtonTooltip,
          _delete,
          color: errorColor,
        ),
      ],
    );
  }

  Future<void> _copy(String code) async {
    _copiedTimer?.cancel();
    setState(() {
      _recentlyCopied = true;
      _copiedTimer = Timer(_copiedDuration, () {
        if (mounted) setState(() => _recentlyCopied = false);
      });
      if (ref.read(hideCodesProvider)) {
        _reveal?.cancel();
        _reveal = Timer(_revealDuration, () {
          if (mounted) setState(() => _reveal = null);
        });
      }
    });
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
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);
    final palette = [
      (colorScheme.primaryContainer, colorScheme.onPrimaryContainer),
      (colorScheme.secondaryContainer, colorScheme.onSecondaryContainer),
      (colorScheme.tertiaryContainer, colorScheme.onTertiaryContainer),
    ];
    final seed = title.runes.fold(0, (sum, rune) => sum + rune);
    final (background, foreground) = palette[seed % palette.length];
    return ExcludeSemantics(
      child: Container(
        width: 38,
        height: 38,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(11),
        ),
        child: Text(
          title.characters.first.toUpperCase(),
          style: textTheme.titleMedium?.copyWith(
            color: foreground,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _Countdown extends StatelessWidget {
  const _Countdown({
    required this.seconds,
    required this.progress,
    required this.color,
  });

  final int seconds;
  final double progress;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);
    return Semantics(
      label: context.l10n.secondsLeft(seconds),
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: 34,
        child: Stack(
          alignment: Alignment.center,
          fit: StackFit.expand,
          children: [
            CircularProgressIndicator(
              value: progress,
              strokeWidth: 3,
              strokeCap: StrokeCap.round,
              color: color,
              backgroundColor: colorScheme.surfaceContainerHighest.withValues(
                alpha: 0.6,
              ),
            ),
            Center(
              child: Text(
                '$seconds',
                style: textTheme.labelSmall?.copyWith(
                  color: color,
                  fontWeight: FontWeight.w700,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:pretty_qr_code/pretty_qr_code.dart';

import '../common/context.dart';

/// Shows one or more QR [codes] for another device to scan.
class QrCodesScreen extends StatefulWidget {
  const QrCodesScreen({
    super.key,
    required this.title,
    required this.codes,
    this.omitted = 0,
  });

  final String title;
  final List<String> codes;

  /// The number of accounts the codes could not represent.
  final int omitted;

  @override
  State<QrCodesScreen> createState() => _QrCodesScreenState();
}

class _QrCodesScreenState extends State<QrCodesScreen> {
  var _index = 0;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);
    final total = widget.codes.length;
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 380),
              child: Column(
                spacing: 20,
                children: [
                  // Always dark on white: many scanners can't read the inverse.
                  AspectRatio(
                    aspectRatio: 1,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: colorScheme.outlineVariant.withValues(
                            alpha: 0.6,
                          ),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.06),
                            blurRadius: 20,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: PrettyQrView.data(
                          data: widget.codes[_index],
                          decoration: const PrettyQrDecoration(
                            shape: PrettyQrSquaresSymbol(),
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (total > 1)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      spacing: 16,
                      children: [
                        _buildStep(-1, Icons.chevron_left),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: colorScheme.surfaceContainerHigh,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            l10n.qrCodePage(_index + 1, total),
                            style: textTheme.labelLarge,
                          ),
                        ),
                        _buildStep(1, Icons.chevron_right),
                      ],
                    ),
                  _InfoBanner(
                    icon: Icons.shield_outlined,
                    text: l10n.qrCodeWarning,
                    backgroundColor: colorScheme.secondaryContainer.withValues(
                      alpha: 0.6,
                    ),
                    foregroundColor: colorScheme.onSecondaryContainer,
                  ),
                  if (widget.omitted > 0)
                    _InfoBanner(
                      icon: Icons.info_outline,
                      text: l10n.transferOmitted(widget.omitted),
                      backgroundColor: colorScheme.errorContainer.withValues(
                        alpha: 0.75,
                      ),
                      foregroundColor: colorScheme.onErrorContainer,
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStep(int offset, IconData icon) {
    final target = _index + offset;
    final labels = MaterialLocalizations.of(context);
    return IconButton.filledTonal(
      tooltip: offset < 0 ? labels.previousPageTooltip : labels.nextPageTooltip,
      onPressed: target >= 0 && target < widget.codes.length
          ? () => setState(() => _index = target)
          : null,
      icon: Icon(icon),
    );
  }
}

class _InfoBanner extends StatelessWidget {
  const _InfoBanner({
    required this.icon,
    required this.text,
    required this.backgroundColor,
    required this.foregroundColor,
  });

  final IconData icon;
  final String text;
  final Color backgroundColor;
  final Color foregroundColor;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    decoration: BoxDecoration(
      color: backgroundColor,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 10,
      children: [
        Icon(icon, size: 18, color: foregroundColor),
        Expanded(
          child: Text(
            text,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: foregroundColor, height: 1.4),
          ),
        ),
      ],
    ),
  );
}

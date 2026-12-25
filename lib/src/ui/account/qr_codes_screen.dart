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
    final total = widget.codes.length;
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: Column(
                spacing: 24,
                children: [
                  // Always dark on white: many scanners can't read the inverse.
                  AspectRatio(
                    aspectRatio: 1,
                    child: Card.filled(
                      margin: EdgeInsets.zero,
                      color: Colors.white,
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
                        Text(l10n.qrCodePage(_index + 1, total)),
                        _buildStep(1, Icons.chevron_right),
                      ],
                    ),
                  Text(l10n.qrCodeWarning, textAlign: TextAlign.center),
                  if (widget.omitted > 0)
                    Text(
                      l10n.transferOmitted(widget.omitted),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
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

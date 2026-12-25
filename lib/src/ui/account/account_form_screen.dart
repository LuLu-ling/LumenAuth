import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../otp/base32.dart';
import '../../otp/otp_account.dart';
import '../../state/accounts.dart';
import '../common/context.dart';
import '../common/feedback.dart';
import '../transfer/export_flow.dart';

/// Edits [account], or creates a new one if it is null.
class AccountFormScreen extends ConsumerStatefulWidget {
  const AccountFormScreen({super.key, this.account});

  final OtpAccount? account;

  @override
  ConsumerState<AccountFormScreen> createState() => _AccountFormScreenState();
}

class _AccountFormScreenState extends ConsumerState<AccountFormScreen> {
  final _form = GlobalKey<FormState>();

  // A new account starts with the defaults of the model.
  late final _initial =
      widget.account ?? OtpAccount(issuer: '', name: '', secret: '');
  late final _issuer = TextEditingController(text: _initial.issuer);
  late final _name = TextEditingController(text: _initial.name);
  late final _secret = TextEditingController(text: _initial.secret);
  late final _period = TextEditingController(text: '${_initial.period}');
  late final _counter = TextEditingController(text: '${_initial.counter}');
  late var _type = _initial.type;
  late var _algorithm = _initial.algorithm;
  late var _digits = _initial.digits;
  late var _isSecretVisible = _isNew;

  bool get _isNew => widget.account == null;

  @override
  void dispose() {
    for (final controller in [_issuer, _name, _secret, _period, _counter]) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(_isNew ? l10n.addAccount : l10n.editAccount)),
      body: SafeArea(
        bottom: false,
        child: Form(
          key: _form,
          child: SingleChildScrollView(
            padding: context.pageInsets(top: 12, end: 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 16,
              children: [
                _textField(
                  _issuer,
                  l10n.service,
                  prefixIcon: Icons.apps_rounded,
                  autofocus: _isNew,
                ),
                _textField(
                  _name,
                  l10n.accountName,
                  prefixIcon: Icons.person_outline_rounded,
                  validator: (name) =>
                      name!.trim().isEmpty && _issuer.text.trim().isEmpty
                      ? l10n.nameRequired
                      : null,
                ),
                _textField(
                  _secret,
                  l10n.secretKey,
                  prefixIcon: Icons.key_outlined,
                  isObscured: !_isSecretVisible,
                  monospace: true,
                  suffix: IconButton(
                    tooltip: _isSecretVisible
                        ? l10n.hideSecret
                        : l10n.showSecret,
                    onPressed: _toggleSecret,
                    icon: Icon(
                      _isSecretVisible
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                    ),
                  ),
                  validator: (secret) =>
                      _isValidSecret(secret!) ? null : l10n.invalidSecret,
                ),
                Card(
                  clipBehavior: Clip.antiAlias,
                  child: ExpansionTile(
                    leading: Icon(
                      Icons.tune_rounded,
                      size: 20,
                      color: colorScheme.primary,
                    ),
                    title: Text(
                      l10n.advancedOptions,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    shape: const Border(),
                    collapsedShape: const Border(),
                    // Collapsed fields must still be validated.
                    maintainState: true,
                    childrenPadding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                    children: _buildAdvancedOptions(context),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          color: colorScheme.surface,
          border: Border(
            top: BorderSide(
              color: colorScheme.outlineVariant.withValues(alpha: 0.45),
            ),
          ),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: context.pageInsets(top: 12, end: 12),
            child: FilledButton(
              onPressed: () => guard(context, _save),
              child: Text(MaterialLocalizations.of(context).saveButtonLabel),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _buildAdvancedOptions(BuildContext context) {
    final l10n = context.l10n;
    return [
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 16,
        children: [
          SegmentedButton(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(value: OtpType.totp, label: Text(l10n.timeBased)),
              ButtonSegment(
                value: OtpType.hotp,
                label: Text(l10n.counterBased),
              ),
            ],
            selected: {_type},
            onSelectionChanged: (type) => setState(() => _type = type.single),
          ),
          _LabeledChoice(
            label: l10n.algorithm,
            options: {
              for (final algorithm in OtpAlgorithm.values)
                algorithm: algorithm.label,
            },
            selected: _algorithm,
            onChanged: (value) => setState(() => _algorithm = value),
          ),
          _LabeledChoice(
            label: l10n.digits,
            options: {
              for (var i = OtpAccount.minDigits; i <= OtpAccount.maxDigits; i++)
                i: '$i',
            },
            selected: _digits,
            onChanged: (value) => setState(() => _digits = value),
          ),
          switch (_type) {
            OtpType.totp => _numberField(
              _period,
              l10n.period,
              min: 1,
              max: OtpAccount.maxPeriod,
            ),
            OtpType.hotp => _numberField(
              _counter,
              l10n.counter,
              min: 0,
              max: OtpAccount.maxCounter,
            ),
          },
        ],
      ),
    ];
  }

  Widget _textField(
    TextEditingController controller,
    String label, {
    IconData? prefixIcon,
    bool autofocus = false,
    bool isObscured = false,
    bool monospace = false,
    Widget? suffix,
    FormFieldValidator<String>? validator,
  }) => TextFormField(
    controller: controller,
    autofocus: autofocus,
    obscureText: isObscured,
    autocorrect: false,
    enableSuggestions: false,
    textInputAction: TextInputAction.next,
    style: monospace
        ? const TextStyle(
            fontFamily: 'monospace',
            letterSpacing: 0.8,
            fontFeatures: [FontFeature.tabularFigures()],
          )
        : null,
    validator: validator,
    decoration: InputDecoration(
      labelText: label,
      prefixIcon: prefixIcon == null ? null : Icon(prefixIcon, size: 20),
      suffixIcon: suffix,
    ),
  );

  Widget _numberField(
    TextEditingController controller,
    String label, {
    required int min,
    required int max,
  }) => TextFormField(
    // Switching the type must not carry over the other field's error.
    key: ObjectKey(controller),
    controller: controller,
    keyboardType: TextInputType.number,
    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
    validator: (text) {
      final value = int.tryParse(text!);
      return value == null || value < min || value > max
          ? context.l10n.invalidNumber(min, max)
          : null;
    },
    decoration: InputDecoration(labelText: label),
  );

  static bool _isValidSecret(String secret) {
    try {
      normalizeBase32(secret);
      return true;
    } on FormatException {
      return false;
    }
  }

  Future<void> _toggleSecret() async {
    final mayShow =
        _isSecretVisible || _isNew || await confirmIdentity(context, ref);
    if (mayShow && mounted) {
      setState(() => _isSecretVisible = !_isSecretVisible);
    }
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final account = OtpAccount(
      id: _initial.id,
      issuer: _issuer.text.trim(),
      name: _name.text.trim(),
      secret: normalizeBase32(_secret.text),
      type: _type,
      algorithm: _algorithm,
      digits: _digits,
      // The field for the other type may hold an invalid number.
      period: int.tryParse(_period.text) ?? _initial.period,
      counter: int.tryParse(_counter.text) ?? _initial.counter,
    );
    final accounts = ref.read(accountsProvider.notifier);
    if (_isNew) {
      final added = await accounts.addAll([account]);
      if (mounted) showMessage(context, context.l10n.accountsAdded(added));
    } else {
      await accounts.replace(account);
    }
    if (mounted) Navigator.pop(context);
  }
}

class _LabeledChoice<T> extends StatelessWidget {
  const _LabeledChoice({
    required this.label,
    required this.options,
    required this.selected,
    required this.onChanged,
  });

  final String label;
  final Map<T, String> options;
  final T selected;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 8,
    children: [
      Text(label, style: Theme.of(context).textTheme.labelLarge),
      SegmentedButton<T>(
        showSelectedIcon: false,
        segments: [
          for (final MapEntry(:key, :value) in options.entries)
            ButtonSegment(value: key, label: Text(value)),
        ],
        selected: {selected},
        onSelectionChanged: (selection) => onChanged(selection.single),
      ),
    ],
  );
}

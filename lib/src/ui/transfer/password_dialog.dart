import 'package:flutter/material.dart';

import '../common/context.dart';

/// Asks for the password of a backup, or a new one if [isNew].
///
/// Pops with the result of [onSubmit], or stays open to try again if that throws.
class PasswordDialog<T> extends StatefulWidget {
  const PasswordDialog({super.key, this.isNew = false, required this.onSubmit});

  final bool isNew;
  final Future<T> Function(String password) onSubmit;

  @override
  State<PasswordDialog<T>> createState() => _PasswordDialogState<T>();
}

class _PasswordDialogState<T> extends State<PasswordDialog<T>> {
  static const _minLength = 8;

  final _form = GlobalKey<FormState>();
  final _password = TextEditingController();
  var _isBusy = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final labels = MaterialLocalizations.of(context);
    return AlertDialog(
      icon: const Icon(Icons.key),
      title: Text(
        widget.isNew ? l10n.setBackupPassword : l10n.enterBackupPassword,
      ),
      content: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 16,
          children: [
            if (widget.isNew) Text(l10n.setBackupPasswordHint),
            _field(
              l10n.password,
              controller: _password,
              autofocus: true,
              isLast: !widget.isNew,
              error: _error,
              validator: (password) =>
                  widget.isNew && password!.length < _minLength
                  ? l10n.passwordTooShort(_minLength)
                  : null,
            ),
            if (widget.isNew)
              _field(
                l10n.confirmPassword,
                isLast: true,
                validator: (password) =>
                    password == _password.text ? null : l10n.passwordMismatch,
              ),
            if (_isBusy) const LinearProgressIndicator(),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(labels.cancelButtonLabel),
        ),
        FilledButton(
          onPressed: _isBusy ? null : _submit,
          child: Text(labels.continueButtonLabel),
        ),
      ],
    );
  }

  Widget _field(
    String label, {
    TextEditingController? controller,
    bool autofocus = false,
    bool isLast = false,
    String? error,
    required FormFieldValidator<String> validator,
  }) => TextFormField(
    controller: controller,
    autofocus: autofocus,
    enabled: !_isBusy,
    obscureText: true,
    textInputAction: isLast ? TextInputAction.done : TextInputAction.next,
    onFieldSubmitted: isLast ? (_) => _submit() : null,
    validator: validator,
    decoration: InputDecoration(
      labelText: label,
      errorText: error,
      border: const OutlineInputBorder(),
    ),
  );

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _isBusy = true;
      _error = null;
    });
    try {
      final result = await widget.onSubmit(_password.text);
      if (mounted) Navigator.pop(context, result);
    } on Exception {
      if (!mounted) return;
      setState(() {
        _isBusy = false;
        _error = context.l10n.wrongPassword;
      });
    }
  }
}

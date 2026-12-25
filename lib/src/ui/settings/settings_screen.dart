import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../state/accounts.dart';
import '../../state/app_lock.dart';
import '../../state/preferences.dart';
import '../common/context.dart';
import '../common/feedback.dart';
import '../transfer/export_flow.dart';
import '../transfer/import_flow.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.settings)),
      body: SafeArea(
        child: ListView(
          padding: context.pageInsets(margin: 0),
          children: [
            _SectionHeader(l10n.appearance),
            const _AppearanceSection(),
            _SectionHeader(l10n.security),
            const _SecuritySection(),
            _SectionHeader(l10n.importAndExport),
            const _TransferSection(),
            _SectionHeader(l10n.about),
            ListTile(
              leading: const Icon(Icons.description_outlined),
              title: Text(l10n.openSourceLicenses),
              onTap: () => showLicensePage(
                context: context,
                applicationName: l10n.appTitle,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
      child: Text(
        title,
        style: textTheme.titleSmall?.copyWith(color: colorScheme.primary),
      ),
    );
  }
}

class _AppearanceSection extends ConsumerWidget {
  const _AppearanceSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    return Column(
      children: [
        ListTile(
          leading: const Icon(Icons.contrast),
          title: Text(l10n.theme),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 8),
            child: SegmentedButton(
              showSelectedIcon: false,
              segments: [
                for (final (mode, label) in [
                  (ThemeMode.system, l10n.themeSystem),
                  (ThemeMode.light, l10n.themeLight),
                  (ThemeMode.dark, l10n.themeDark),
                ])
                  ButtonSegment(value: mode, label: Text(label)),
              ],
              selected: {ref.watch(themeModeProvider)},
              onSelectionChanged: (selection) =>
                  ref.read(themeModeProvider.notifier).set(selection.single),
            ),
          ),
        ),
        SwitchListTile(
          secondary: const Icon(Icons.palette_outlined),
          title: Text(l10n.systemColors),
          subtitle: Text(l10n.systemColorsHint),
          value: ref.watch(systemColorsProvider),
          onChanged: ref.read(systemColorsProvider.notifier).set,
        ),
        ListTile(
          leading: const Icon(Icons.language),
          title: Text(l10n.language),
          trailing: DropdownMenu(
            requestFocusOnTap: false,
            initialSelection: ref.watch(languageProvider),
            dropdownMenuEntries: [
              for (final language in AppLanguage.values)
                DropdownMenuEntry(
                  value: language,
                  label: language.nativeName ?? l10n.languageSystem,
                ),
            ],
            onSelected: (language) =>
                ref.read(languageProvider.notifier).set(language!),
          ),
        ),
      ],
    );
  }
}

class _SecuritySection extends ConsumerWidget {
  const _SecuritySection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final canLock = ref.watch(deviceAuthAvailableProvider).value ?? false;
    return Column(
      children: [
        SwitchListTile(
          secondary: const Icon(Icons.fingerprint),
          title: Text(l10n.appLock),
          subtitle: Text(canLock ? l10n.appLockHint : l10n.appLockUnavailable),
          value: ref.watch(appLockEnabledProvider),
          onChanged: canLock
              ? (enabled) => ref
                    .read(appLockProvider.notifier)
                    .setEnabled(enabled, l10n.authenticationReason)
              : null,
        ),
        SwitchListTile(
          secondary: const Icon(Icons.password),
          title: Text(l10n.hideCodes),
          subtitle: Text(l10n.hideCodesHint),
          value: ref.watch(hideCodesProvider),
          onChanged: ref.read(hideCodesProvider.notifier).set,
        ),
      ],
    );
  }
}

class _TransferSection extends ConsumerWidget {
  const _TransferSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final isReady = ref.watch(
      accountsProvider.select((it) => it.hasValue && !it.hasError),
    );
    return Column(
      children: [
        for (final (icon, title, hint, action) in [
          (
            Icons.file_open_outlined,
            l10n.importFile,
            l10n.importFileHint,
            importFile,
          ),
          (
            Icons.enhanced_encryption_outlined,
            l10n.exportEncrypted,
            l10n.exportEncryptedHint,
            exportEncrypted,
          ),
          (
            Icons.text_snippet_outlined,
            l10n.exportPlain,
            l10n.exportPlainHint,
            exportPlainText,
          ),
          (
            Icons.qr_code_2,
            l10n.transferQr,
            l10n.transferQrHint,
            exportQrCodes,
          ),
        ])
          ListTile(
            enabled: isReady,
            leading: Icon(icon),
            title: Text(title),
            subtitle: Text(hint),
            onTap: () => guard(context, () => action(context, ref)),
          ),
      ],
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../state/accounts.dart';
import '../../state/app_lock.dart';
import '../../state/preferences.dart';
import '../common/app_icon.dart';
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
          padding: context.pageInsets(top: 4, end: 32),
          children: [
            _SectionHeader(l10n.appearance),
            const _SettingsCard(child: _AppearanceSection()),
            _SectionHeader(l10n.security),
            const _SettingsCard(child: _SecuritySection()),
            _SectionHeader(l10n.importAndExport),
            const _SettingsCard(child: _TransferSection()),
            _SectionHeader(l10n.about),
            const _SettingsCard(child: _AboutSection()),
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
      padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
      child: Text(
        title,
        style: textTheme.labelLarge?.copyWith(
          color: colorScheme.primary,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.2,
        ),
      ),
    );
  }
}

class _SettingsCard extends StatelessWidget {
  const _SettingsCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      Card(clipBehavior: Clip.antiAlias, child: child);
}

class _TileIcon extends StatelessWidget {
  const _TileIcon(this.icon, {this.enabled = true});

  final IconData icon;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: (enabled
                ? colorScheme.secondaryContainer
                : colorScheme.surfaceContainerHighest)
            .withValues(alpha: 0.75),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(
        icon,
        size: 19,
        color: enabled
            ? colorScheme.onSecondaryContainer
            : colorScheme.onSurfaceVariant.withValues(alpha: 0.5),
      ),
    );
  }
}

Widget _tileDivider(BuildContext context) => Divider(
  height: 1,
  indent: 68,
  endIndent: 16,
  color: Theme.of(context).colorScheme.outlineVariant.withValues(alpha: 0.45),
);

class _AppearanceSection extends ConsumerWidget {
  const _AppearanceSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              Row(
                spacing: 16,
                children: [
                  const _TileIcon(Icons.contrast),
                  Text(l10n.theme, style: textTheme.bodyLarge),
                ],
              ),
              SegmentedButton<ThemeMode>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(
                    value: ThemeMode.system,
                    icon: const Icon(Icons.brightness_auto_outlined, size: 16),
                    label: Text(l10n.themeSystem),
                  ),
                  ButtonSegment(
                    value: ThemeMode.light,
                    icon: const Icon(Icons.light_mode_outlined, size: 16),
                    label: Text(l10n.themeLight),
                  ),
                  ButtonSegment(
                    value: ThemeMode.dark,
                    icon: const Icon(Icons.dark_mode_outlined, size: 16),
                    label: Text(l10n.themeDark),
                  ),
                ],
                selected: {ref.watch(themeModeProvider)},
                onSelectionChanged: (selection) =>
                    ref.read(themeModeProvider.notifier).set(selection.single),
              ),
            ],
          ),
        ),
        _tileDivider(context),
        SwitchListTile(
          secondary: const _TileIcon(Icons.palette_outlined),
          title: Text(l10n.systemColors),
          subtitle: Text(l10n.systemColorsHint),
          value: ref.watch(systemColorsProvider),
          onChanged: ref.read(systemColorsProvider.notifier).set,
        ),
        _tileDivider(context),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              const _TileIcon(Icons.language),
              const SizedBox(width: 16),
              Expanded(child: Text(l10n.language, style: textTheme.bodyLarge)),
              const SizedBox(width: 12),
              DropdownMenu<AppLanguage>(
                width: 152,
                requestFocusOnTap: false,
                textStyle: textTheme.bodyMedium,
                inputDecorationTheme: InputDecorationTheme(
                  isDense: true,
                  filled: true,
                  fillColor: colorScheme.surfaceContainerHigh.withValues(
                    alpha: 0.65,
                  ),
                  constraints: const BoxConstraints.tightFor(height: 40),
                  suffixIconConstraints: const BoxConstraints(
                    minWidth: 36,
                    minHeight: 40,
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide.none,
                  ),
                ),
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
            ],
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
          secondary: _TileIcon(Icons.fingerprint, enabled: canLock),
          title: Text(l10n.appLock),
          subtitle: Text(canLock ? l10n.appLockHint : l10n.appLockUnavailable),
          value: ref.watch(appLockEnabledProvider),
          onChanged: canLock
              ? (enabled) => ref
                    .read(appLockProvider.notifier)
                    .setEnabled(enabled, l10n.authenticationReason)
              : null,
        ),
        _tileDivider(context),
        SwitchListTile(
          secondary: const _TileIcon(Icons.password),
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
    final items = [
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
    ];
    return Column(
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) _tileDivider(context),
          ListTile(
            enabled: isReady,
            leading: _TileIcon(items[i].$1, enabled: isReady),
            title: Text(items[i].$2),
            subtitle: Text(items[i].$3),
            trailing: Icon(
              Icons.chevron_right_rounded,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            onTap: () => guard(context, () => items[i].$4(context, ref)),
          ),
        ],
      ],
    );
  }
}

class _AboutSection extends StatelessWidget {
  const _AboutSection();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            spacing: 14,
            children: [
              const AppIcon(size: 46),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.appTitle,
                      style: textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'v1.0.0',
                      style: textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        _tileDivider(context),
        ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 4,
          ),
          leading: const _TileIcon(Icons.description_outlined),
          title: Text(l10n.openSourceLicenses),
          trailing: Icon(
            Icons.chevron_right_rounded,
            color: colorScheme.onSurfaceVariant,
          ),
          onTap: () => showLicensePage(
            context: context,
            applicationName: l10n.appTitle,
            applicationIcon: const Padding(
              padding: EdgeInsets.all(12),
              child: AppIcon(size: 56),
            ),
          ),
        ),
      ],
    );
  }
}

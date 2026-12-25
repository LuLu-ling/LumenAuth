import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../otp/otp_account.dart';
import '../../state/accounts.dart';
import '../common/app_icon.dart';
import '../common/context.dart';
import '../common/feedback.dart';
import '../common/placeholder_view.dart';
import '../settings/settings_screen.dart';
import '../transfer/import_flow.dart';
import 'account_tile.dart';
import 'add_account_sheet.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);
    ref.listen(accountsProvider, (_, next) {
      if ((next.value?.isEmpty ?? false) && _search.text.isNotEmpty) {
        _search.clear();
      }
    });
    final accounts = ref.watch(accountsProvider);
    final accountCount = accounts.value?.length ?? 0;
    final hasAccounts = accounts.hasValue && accountCount > 0;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: context.pageInsets(top: 10, end: hasAccounts ? 8 : 4),
              child: Row(
                children: [
                  const AppIcon(size: 32),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Row(
                      children: [
                        Flexible(
                          child: Text(
                            l10n.appTitle,
                            style: textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.2,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (hasAccounts) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: colorScheme.secondaryContainer,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              '$accountCount',
                              style: textTheme.labelMedium?.copyWith(
                                color: colorScheme.onSecondaryContainer,
                                fontWeight: FontWeight.w600,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: l10n.settings,
                    onPressed: () => context.push(const SettingsScreen()),
                    icon: const Icon(Icons.settings_outlined),
                  ),
                ],
              ),
            ),
            if (hasAccounts)
              Padding(
                padding: context.pageInsets(top: 2, end: 8),
                child: SearchBar(
                  controller: _search,
                  hintText: l10n.searchHint,
                  elevation: const WidgetStatePropertyAll(0),
                  backgroundColor: WidgetStatePropertyAll(
                    colorScheme.surfaceContainerHigh.withValues(alpha: 0.7),
                  ),
                  constraints: const BoxConstraints(
                    minHeight: 46,
                    maxHeight: 46,
                  ),
                  padding: const WidgetStatePropertyAll(
                    EdgeInsets.symmetric(horizontal: 12),
                  ),
                  leading: Icon(
                    Icons.search,
                    size: 20,
                    color: colorScheme.onSurfaceVariant,
                  ),
                  trailing: [
                    if (_search.text.isNotEmpty)
                      IconButton(
                        tooltip: l10n.clearSearch,
                        visualDensity: VisualDensity.compact,
                        onPressed: () => setState(_search.clear),
                        icon: const Icon(Icons.close, size: 20),
                      ),
                  ],
                  onChanged: (_) => setState(() {}),
                ),
              ),
            Expanded(
              child: switch (accounts) {
                AsyncValue(hasError: true) => const _VaultError(),
                AsyncValue(:final value?) => _AccountList(
                  value,
                  query: _search.text,
                  onClearSearch: () => setState(_search.clear),
                ),
                _ => const Center(child: CircularProgressIndicator()),
              },
            ),
          ],
        ),
      ),
      floatingActionButton: accounts.hasValue && !accounts.hasError
          ? FloatingActionButton.extended(
              onPressed: () => showAddAccountSheet(context, ref),
              icon: const Icon(Icons.add),
              label: Text(l10n.addAccount),
            )
          : null,
    );
  }
}

class _AccountList extends ConsumerWidget {
  const _AccountList(
    this.accounts, {
    required this.query,
    required this.onClearSearch,
  });

  final List<OtpAccount> accounts;
  final String query;
  final VoidCallback onClearSearch;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    if (accounts.isEmpty) {
      return PlaceholderView(
        leading: const AppIcon(size: 76, showShadow: true),
        title: l10n.noAccounts,
        message: l10n.noAccountsHint,
        actions: [
          OutlinedButton.icon(
            onPressed: () => guard(context, () => importFile(context, ref)),
            icon: const Icon(Icons.file_open_outlined, size: 18),
            label: Text(l10n.importFile),
          ),
        ],
      );
    }
    final visible = accounts.where((it) => it.matches(query)).toList();
    if (visible.isEmpty) {
      return PlaceholderView(
        icon: Icons.search_off_rounded,
        title: l10n.noMatches,
        actions: [
          TextButton.icon(
            onPressed: onClearSearch,
            icon: const Icon(Icons.close, size: 18),
            label: Text(l10n.clearSearch),
          ),
        ],
      );
    }
    return ReorderableListView.builder(
      // Leaves room for the floating action button.
      padding: context.pageInsets(top: 4, end: 96),
      buildDefaultDragHandles: false,
      proxyDecorator: (child, _, _) =>
          Material(type: MaterialType.transparency, child: child),
      itemCount: visible.length,
      onReorderItem: (from, to) => guard(
        context,
        () => ref.read(accountsProvider.notifier).move(from, to),
      ),
      itemBuilder: (_, index) => ReorderableDelayedDragStartListener(
        key: ObjectKey(visible[index].id),
        index: index,
        // Positions in a filtered list don't correspond to stored ones.
        enabled: visible.length == accounts.length,
        child: AccountTile(visible[index]),
      ),
    );
  }
}

class _VaultError extends ConsumerWidget {
  const _VaultError();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    return PlaceholderView(
      icon: Icons.error_outline,
      title: l10n.vaultError,
      message: l10n.vaultErrorHint,
      actions: [
        FilledButton(
          onPressed: () => ref.invalidate(accountsProvider),
          child: Text(l10n.retry),
        ),
        TextButton(
          onPressed: () => _startFresh(context, ref),
          child: Text(l10n.startFresh),
        ),
      ],
    );
  }

  Future<void> _startFresh(BuildContext context, WidgetRef ref) async {
    final l10n = context.l10n;
    final confirmed = await confirmAction(
      context,
      title: l10n.startFresh,
      message: l10n.startFreshHint,
      action: l10n.startFresh,
    );
    if (!confirmed || !context.mounted) return;
    await guard(context, ref.read(accountsProvider.notifier).reset);
  }
}

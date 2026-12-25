import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../otp/otp_account.dart';
import '../../state/accounts.dart';
import '../common/context.dart';
import '../common/feedback.dart';
import '../common/placeholder_view.dart';
import '../settings/settings_screen.dart';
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
    final accounts = ref.watch(accountsProvider);
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: context.pageInsets(top: 12, end: 4),
              child: SearchBar(
                controller: _search,
                hintText: l10n.searchHint,
                elevation: const WidgetStatePropertyAll(0),
                leading: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 8),
                  child: Icon(Icons.search),
                ),
                trailing: [
                  if (_search.text.isNotEmpty)
                    IconButton(
                      tooltip: l10n.clearSearch,
                      onPressed: () => setState(_search.clear),
                      icon: const Icon(Icons.close),
                    ),
                  IconButton(
                    tooltip: l10n.settings,
                    onPressed: () => context.push(const SettingsScreen()),
                    icon: const Icon(Icons.settings_outlined),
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
  const _AccountList(this.accounts, {required this.query});

  final List<OtpAccount> accounts;
  final String query;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    if (accounts.isEmpty) {
      return PlaceholderView(
        icon: Icons.shield_outlined,
        title: l10n.noAccounts,
        message: l10n.noAccountsHint,
      );
    }
    final visible = accounts.where((it) => it.matches(query)).toList();
    if (visible.isEmpty) {
      return PlaceholderView(icon: Icons.search_off, title: l10n.noMatches);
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

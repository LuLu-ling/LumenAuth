import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../otp/otp_account.dart';
import '../security/vault.dart';

/// Overridden at startup, once the storage location is known.
final vaultProvider = Provider<Vault>((ref) => throw UnimplementedError());

final accountsProvider = AsyncNotifierProvider<Accounts, List<OtpAccount>>(
  Accounts.new,
);

/// The user's accounts, in display order.
///
/// Changes show immediately. If saving one fails, the list goes back to what is
/// stored and the returned future completes with the error.
class Accounts extends AsyncNotifier<List<OtpAccount>> {
  Vault get _vault => ref.read(vaultProvider);

  @override
  Future<List<OtpAccount>> build() => ref.watch(vaultProvider).load();

  /// Adds the accounts that don't exist yet and returns how many there were.
  Future<int> addAll(Iterable<OtpAccount> accounts) async {
    final current = state.requireValue;
    final known = {for (final account in current) account.credential};
    final added = [
      for (final account in accounts)
        if (known.add(account.credential)) account,
    ];
    if (added.isNotEmpty) await _commit([...current, ...added]);
    return added.length;
  }

  Future<void> replace(OtpAccount account) => _commit([
    for (final existing in state.requireValue)
      existing.id == account.id ? account : existing,
  ]);

  Future<void> remove(OtpAccount account) => _commit([
    for (final existing in state.requireValue)
      if (existing.id != account.id) existing,
  ]);

  Future<void> move(int from, int to) {
    final accounts = [...state.requireValue];
    accounts.insert(to, accounts.removeAt(from));
    return _commit(accounts);
  }

  /// Starts over with an empty list after the vault became unreadable.
  Future<void> reset() async {
    await _vault.archive();
    ref.invalidateSelf();
  }

  Future<void> _commit(List<OtpAccount> accounts) async {
    state = AsyncData(accounts);
    try {
      await _vault.save(accounts);
    } catch (_) {
      ref.invalidateSelf();
      rethrow;
    }
  }
}

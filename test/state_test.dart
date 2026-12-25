import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumen_auth/src/state/accounts.dart';

import 'support/fakes.dart';

void main() {
  late FakeVault vault;
  late ProviderContainer container;

  Accounts notifier() => container.read(accountsProvider.notifier);
  List<String> issuers() => [
    for (final it in container.read(accountsProvider).requireValue) it.issuer,
  ];

  setUp(() async {
    vault = FakeVault([account('A'), account('B'), account('C')]);
    container = ProviderContainer.test(
      retry: (_, _) => null,
      overrides: [vaultProvider.overrideWithValue(vault)],
    );
    container.listen(accountsProvider, (_, _) {});
    await container.read(accountsProvider.future);
  });

  test('skips duplicates when adding', () async {
    final added = await notifier().addAll([
      account('A'),
      account('D'),
      account('D'),
    ]);
    expect(added, 1);
    expect(issuers(), ['A', 'B', 'C', 'D']);
    expect(vault.accounts, hasLength(4));
  });

  test('replaces, moves and removes accounts', () async {
    final [a, b, _] = container.read(accountsProvider).requireValue;
    await notifier().move(0, 2);
    expect(issuers(), ['B', 'C', 'A']);
    await notifier().replace(b.withNextCounter());
    expect(vault.accounts.first.counter, 1);
    await notifier().remove(a);
    expect(issuers(), ['B', 'C']);
  });

  test('goes back to the stored accounts if saving fails', () async {
    vault.saveError = Exception('Disk full');
    await expectLater(notifier().addAll([account('D')]), throwsException);
    await container.read(accountsProvider.future);
    expect(issuers(), ['A', 'B', 'C']);
  });
}

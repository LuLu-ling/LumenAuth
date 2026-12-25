import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumen_auth/src/crypto/sealed_box.dart';
import 'package:lumen_auth/src/security/vault.dart';
import 'package:lumen_auth/src/transfer/otpauth_uri.dart';

import 'support/fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory directory;
  late File file;

  Vault open() => Vault(file, const FlutterSecureStorage());

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    directory = Directory.systemTemp.createTempSync('lumen_auth_test');
    file = File('${directory.path}/vault.bin');
  });
  tearDown(() => directory.deleteSync(recursive: true));

  test('starts empty and keeps accounts across restarts', () async {
    expect(await open().load(), isEmpty);
    final accounts = [account('Acme'), account('Größe')];
    await open().save(accounts);
    expect(encodeUriList(await open().load()), encodeUriList(accounts));
  });

  test('can store an empty list', () async {
    await open().save([account('Acme')]);
    await open().save([]);
    expect(await open().load(), isEmpty);
  });

  test('never writes a secret in plain text', () async {
    await open().save([account('Acme')]);
    final content = String.fromCharCodes(await file.readAsBytes());
    expect(content, isNot(contains(rfcSecret)));
    expect(content, isNot(contains('Acme')));
  });

  test('applies concurrent saves in order', () async {
    final vault = open();
    await Future.wait([
      for (var i = 0; i < 10; i++) vault.save([account('Service $i')]),
    ]);
    expect((await vault.load()).single.issuer, 'Service 9');
  });

  test('reports a lost key or damaged file and leaves it untouched', () async {
    await open().save([account('Acme')]);
    final original = await file.readAsBytes();

    FlutterSecureStorage.setMockInitialValues({});
    await expectLater(open().load(), throwsA(isA<UnsealException>()));
    expect(await file.readAsBytes(), original);
  });

  test('archives an unreadable vault instead of deleting it', () async {
    await file.writeAsString('damaged');
    final vault = open();
    await vault.archive();
    expect(await vault.load(), isEmpty);
    final backup = directory.listSync().single as File;
    expect(await backup.readAsString(), 'damaged');
  });
}

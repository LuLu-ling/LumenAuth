import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumen_auth/src/otp/otp_account.dart';
import 'package:lumen_auth/src/platform/qr_image.dart';
import 'package:lumen_auth/src/crypto/sealed_box.dart';
import 'package:lumen_auth/src/state/preferences.dart';
import 'package:lumen_auth/src/transfer/google_migration.dart';
import 'package:lumen_auth/src/ui/account/qr_codes_screen.dart';
import 'package:pretty_qr_code/pretty_qr_code.dart';

import 'support/fakes.dart';

void main() {
  /// The last text copied to the clipboard.
  String? clipboard;

  setUp(() {
    clipboard = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          switch (call.method) {
            case 'Clipboard.setData':
              clipboard = (call.arguments as Map)['text'] as String;
            case 'Clipboard.getData':
              return {'text': clipboard};
          }
          return null;
        });
  });

  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  Future<void> openMenu(WidgetTester tester) async {
    await tester.tap(find.byType(PopupMenuButton<VoidCallback>).first);
    await tester.pumpAndSettle();
  }

  testWidgets('adds an account by hand and copies its code', (tester) async {
    final vault = FakeVault();
    await pumpApp(tester, vault: vault);
    expect(find.text('No accounts yet'), findsOneWidget);

    await tapText(tester, 'Add account');
    await tapText(tester, 'Enter details manually');
    await tapText(tester, 'Save');
    expect(find.text('Enter a service or an account name'), findsOneWidget);
    expect(find.text('Enter a valid Base32 key'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).at(0), 'Acme');
    await tester.enterText(find.byType(TextFormField).at(2), rfcSecret);
    await tapText(tester, 'Save');
    expect(vault.accounts.single.issuer, 'Acme');

    await tapText(tester, '287 082');
    expect(clipboard, '287082');
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.check_rounded), findsNothing);
  });

  testWidgets('imports a setup link from the clipboard', (tester) async {
    final vault = FakeVault();
    await pumpApp(tester, vault: vault);
    clipboard = encodeMigrationUris([account('A'), account('B')]).single;
    await tapText(tester, 'Add account');
    await tapText(tester, 'Paste from clipboard');
    expect(find.text('2 accounts added'), findsOneWidget);
    expect(vault.accounts, hasLength(2));
  });

  testWidgets('searches, edits and deletes accounts', (tester) async {
    final vault = FakeVault([account('Acme'), account('Globex')]);
    await pumpApp(tester, vault: vault);

    await tester.enterText(find.byType(SearchBar), 'zzz');
    await tester.pumpAndSettle();
    expect(find.text('No matching accounts'), findsOneWidget);
    await tapText(tester, 'Clear search');
    expect(find.text('Acme'), findsOneWidget);
    expect(find.text('Globex'), findsOneWidget);

    await tester.enterText(find.byType(SearchBar), 'glo');
    await tester.pumpAndSettle();
    expect(find.text('Acme'), findsNothing);

    await openMenu(tester);
    await tapText(tester, 'Edit');
    await tester.enterText(find.byType(TextFormField).at(0), 'Globex 2');
    await tapText(tester, 'Save');
    expect(vault.accounts.last.issuer, 'Globex 2');

    await openMenu(tester);
    await tapText(tester, 'Delete');
    expect(find.text('Delete Globex 2?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();
    expect(vault.accounts.single.issuer, 'Acme');
  });

  testWidgets('reorders accounts with a long press', (tester) async {
    final vault = FakeVault([
      account('Alpha'),
      account('Beta'),
      account('Gamma'),
    ]);
    await pumpApp(tester, vault: vault);
    final drag = await tester.startGesture(tester.getCenter(find.text('Beta')));
    await tester.pump(kLongPressTimeout + const Duration(milliseconds: 100));
    for (var i = 0; i < 10; i++) {
      await drag.moveBy(const Offset(0, -10));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await drag.up();
    await tester.pumpAndSettle();
    expect(vault.accounts.map((it) => it.issuer), ['Beta', 'Alpha', 'Gamma']);
  });

  testWidgets('advances counter-based codes', (tester) async {
    final vault = FakeVault([account('Acme', type: OtpType.hotp)]);
    await pumpApp(tester, vault: vault);
    expect(find.text('755 224'), findsOneWidget);
    await tester.tap(find.byTooltip('Next code'));
    await tester.pumpAndSettle();
    expect(find.text('287 082'), findsOneWidget);
    expect(vault.accounts.single.counter, 1);
  });

  testWidgets('reveals hidden codes only briefly', (tester) async {
    await pumpApp(
      tester,
      vault: FakeVault([account('Acme')]),
      preferences: {'hide_codes': true},
    );
    expect(find.text('287 082'), findsNothing);
    await tester.tap(find.text('Acme'));
    await tester.pump();
    expect(find.text('287 082'), findsOneWidget);
    expect(clipboard, '287082');
    await tester.pump(const Duration(seconds: 11));
    expect(find.text('287 082'), findsNothing);
  });

  testWidgets('recovers from an unreadable vault', (tester) async {
    final vault = FakeVault()..loadError = const UnsealException();
    await pumpApp(tester, vault: vault);
    expect(find.text("Your accounts couldn't be opened"), findsOneWidget);
    expect(find.byType(FloatingActionButton), findsNothing);
    await tapText(tester, 'Start fresh');
    await tester.tap(find.widgetWithText(FilledButton, 'Start fresh'));
    await tester.pumpAndSettle();
    expect(find.text('No accounts yet'), findsOneWidget);
  });

  testWidgets('tells the user when saving fails', (tester) async {
    final vault = FakeVault([account('Acme', type: OtpType.hotp)])
      ..saveError = Exception();
    await pumpApp(tester, vault: vault);
    await tester.tap(find.byTooltip('Next code'));
    await tester.pumpAndSettle();
    expect(
      find.text('Something went wrong. Please try again.'),
      findsOneWidget,
    );
    expect(find.text('755 224'), findsOneWidget);
  });

  group('App lock', () {
    void sendToBackground(WidgetTester tester) {
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
    }

    void bringBack(WidgetTester tester) {
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
    }

    testWidgets('hides the accounts until the user is verified', (
      tester,
    ) async {
      final auth = FakeDeviceAuth()..succeeds = false;
      await pumpApp(
        tester,
        vault: FakeVault([account('Acme')]),
        deviceAuth: auth,
        preferences: {'app_lock': true},
      );
      expect(find.text('Lumen Auth is locked'), findsOneWidget);
      expect(find.text('Acme'), findsNothing);
      expect(auth.prompts, 1);

      auth.succeeds = true;
      await tapText(tester, 'Unlock');
      expect(find.text('Acme'), findsOneWidget);
    });

    testWidgets('locks again in the background, prompting once', (
      tester,
    ) async {
      final auth = FakeDeviceAuth();
      await pumpApp(
        tester,
        vault: FakeVault([account('Acme')]),
        deviceAuth: auth,
        preferences: {'app_lock': true},
      );
      expect(find.text('Acme'), findsOneWidget);

      auth.succeeds = false;
      sendToBackground(tester);
      bringBack(tester);
      await tester.pumpAndSettle();
      expect(find.text('Lumen Auth is locked'), findsOneWidget);
      // One prompt at startup and one now, not a loop.
      expect(auth.prompts, 2);
    });
  });

  testWidgets('draws QR codes that can be read back', (tester) async {
    final codes = encodeMigrationUris([
      for (var i = 0; i < 10; i++) account('Service number $i'),
    ]);
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: RepaintBoundary(
            child: ColoredBox(
              color: Colors.white,
              child: SizedBox.square(
                dimension: 400,
                child: PrettyQrView.data(
                  data: codes.single,
                  decoration: const PrettyQrDecoration(
                    shape: PrettyQrSquaresSymbol(),
                    quietZone: PrettyQrQuietZone.standard,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find
          .ancestor(
            of: find.byType(ColoredBox),
            matching: find.byType(RepaintBoundary),
          )
          .first,
    );
    final text = await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      return readQrImage(png!.buffer.asUint8List());
    });
    expect(text, codes.single);
  });

  testWidgets('finds no QR code in other data', (tester) async {
    final text = await tester.runAsync(
      () => readQrImage(Uint8List.fromList([1, 2, 3])),
    );
    expect(text, isNull);
  });

  for (final language in AppLanguage.values) {
    testWidgets('fits a small phone in ${language.name}', (tester) async {
      await pumpApp(
        tester,
        size: const Size(360, 640),
        preferences: {'language': language.name},
        vault: FakeVault([
          account('A service with a very long name indeed', digits: 8),
          account('Slow', period: 60),
        ]),
      );
      await tester.tap(find.byIcon(Icons.settings_outlined));
      await tester.pumpAndSettle();
      await tester.dragUntilVisible(
        find.byIcon(Icons.qr_code_2),
        find.byType(ListView),
        const Offset(0, -200),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.qr_code_2));
      await tester.pumpAndSettle();
      expect(find.byType(QrCodesScreen), findsOneWidget);
    });
  }

  testWidgets('switches the language immediately', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownMenu<AppLanguage>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('繁體中文').last);
    await tester.pumpAndSettle();
    expect(find.text('設定'), findsOneWidget);
  });
}

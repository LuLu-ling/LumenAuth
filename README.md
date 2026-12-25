# Lumen Auth

A Material 3 two-factor authenticator for Android, macOS, Windows and Linux, built with Flutter.

## Features

- Time-based (TOTP) and counter-based (HOTP) codes with SHA-1, SHA-256 or SHA-512 and 6–8 digits
- Add accounts by camera, QR code image, clipboard (link or screenshot) or by hand
- Search, edit, delete, and long-press to reorder
- Import and export:

  | Format | Import | Export |
  | --- | :-: | :-: |
  | Password-encrypted backup (`.json`) | ✓ | ✓ |
  | List of `otpauth://` links (`.txt`) | ✓ | ✓ |
  | Google Authenticator transfer QR codes | ✓ | ✓ |

- App lock with biometrics or the device's screen lock, and optional hidden codes
- Light and dark themes that can follow the system's colours
- English (US and UK), Simplified Chinese and Traditional Chinese

| | Android | macOS | Windows | Linux |
| --- | :-: | :-: | :-: | :-: |
| Camera scanner | ✓ | ✓ | – | – |
| App lock | ✓ | ✓ | ✓ | – |

## Development

The Flutter version is pinned in `.fvmrc`; use [fvm](https://fvm.app), or drop the `fvm` prefix if yours matches.

```sh
fvm flutter pub get    # also generates the localizations
fvm flutter run
fvm flutter test
fvm flutter build macos   # or: apk, windows, linux
```

Platform requirements beyond Flutter's own:

- **Windows:** the "C++ ATL" component of the Visual Studio Build Tools
- **Linux:** `libsecret-1-dev` to build, and a keyring service such as GNOME Keyring to run
- **macOS:** none, but without a signing team every rebuild has a new identity, so macOS asks again whether it may use the keychain

## Architecture

```
lib/src/
├── otp/        Account model and code generation
├── crypto/     Authenticated encryption
├── transfer/   Formats: otpauth links, Google migration, encrypted backup
├── security/   Vault, device authentication
├── platform/   Files, clipboard, QR code images
├── state/      Riverpod providers
└── ui/         Screens, grouped by feature
```

Dependencies only point one way: `ui` → `state` → `security` → `transfer` → `otp` and `crypto`. Only `ui` builds widgets or uses localized text.

An `otpauth://` link is the only serialized form of an account. The vault, backups, plain-text exports and QR codes all share that one codec.

### Security

- **Vault:** accounts are stored in one file, encrypted with AES-256-GCM. Its random key lives in the Android Keystore, macOS Keychain, Windows secure storage or Linux Secret Service. An unreadable vault is never overwritten.
- **Backup:** `data` is `nonce (12) | ciphertext | tag (16)`, AES-256-GCM, with a key derived by Argon2id (19 MiB, 2 iterations, 1 lane, 16-byte salt).
- **Android:** screenshots and system backups are disabled. The camera scanner bundles Google ML Kit, which may send usage metrics to Google.
- The app itself makes no network requests.

### Adding a language

Add `lib/l10n/app_<locale>.arb` and an entry in `AppLanguage`. A regional variant such as `en_GB` only needs the messages that differ.

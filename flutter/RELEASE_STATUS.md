# Dietograms 1.8.6+16 — saved source release

Saved 8 December 2026. The original website remains at the repository root; the shared Dart/Flutter application is under `flutter/`.

The latest changes create generator accounts using an isolated Firebase Authentication session, preserve the owner's session, and grant membership through owner-authorized Firestore writes. A failed membership confirmation retains a copyable account ID for recovery. The missing Cloud Function is no longer required by the Dart flow. The original JavaScript website still uses its separately prepared Admin callable for account provisioning.

## Verification

- 159 Flutter tests passed.
- Flutter static analysis passed.
- Flutter web release build passed.
- 30 Firestore permission tests passed on 1 December 2026.
- Published Firebase rules include canonical generator roles, notifications, private read receipts and own usage reads.

## Still to verify

The latest native builds have not been produced or installed by this save operation. Rebuild macOS with `bash scripts/run_macos.sh` from the Flutter directory, then test real account creation and generator sign-in. The previous Mac package was version 1.8.5; its signing was rejected during the agent launch attempt. Xcode cache permissions prevented rebuilding here. iOS and Android need the latest source built and tested on devices. Windows needs a Windows machine.

Real model generation and live payments remain unconnected. The labelled generation test is available without credits or practice writes.

Local `firebase.*.local.json` files, signing credentials, dependency caches and built binaries are excluded from Git. Existing local configuration files remain in the original `DIA-FLUTTER` directory. Use the supplied example configuration when setting up another machine.

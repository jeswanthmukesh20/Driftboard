# Driftboard

Driftboard helps you see where your screen time goes. Compare devices, open an hour to see which apps were active, and build a streak by staying under your daily goal. Invite friends to a private leaderboard or opt into the global Wall of Shame.

Built with Flutter, Firebase Authentication and Realtime Database. **Bring your own Firebase project.** The public builds contain no hosted account or default production project.

## Pick a build

| Platform | Release file | What to expect |
| --- | --- | --- |
| macOS | DMG | Drag Driftboard to Applications. This build is ad hoc signed and unnotarized. macOS may block it. |
| Debian 12 / Ubuntu 22.04 amd64 | DEB | Run `sudo apt install ./driftboard_1.0.1-1_amd64.deb`. Foreground tracking needs X11 and a desktop keyring supports sign-in. |
| Android | APK | Install the signed APK and grant Usage Access. The AAB is for Play distribution. |
| iPhone | Unsigned IPA | Developer artifact only. Build from source with your Google callback scheme and Apple signing identity for a working installation. |

Verify downloads against SHA256SUMS. Back up local history before replacing an existing installation. A change of signing identity may prevent an in-place upgrade. A previous session without a matching database requires a fresh Google sign-in.

## Connect a backend

1. Create a Firebase project and a Realtime Database. Register a web app for its client settings. Deploy [the database rules](database.rules.json) from the repository root with `firebase deploy --only database --project YOUR_PROJECT_ID`. Use a new database to avoid replacing unrelated rules.
2. Enable Google authentication. For desktop browser sign-in add `localhost` to authorized domains. Enable Anonymous authentication only if you want QR pairing. All devices in a group must connect to the same project.
3. For Android register `dev.glassminute.driftboard` with the signing certificate SHA-1 of the APK you install. Run `apksigner verify --print-certs Driftboard-android.apk` to inspect it. Use your Google **web** OAuth client ID as serverClientId.
4. Copy [the six-field template](firebase.example.json) to `firebase.local.json` and replace every placeholder. Use the exact database URL without a trailing slash. On first launch choose this file, then continue with Google. Use only a backend you trust. Its administrators can access synced data.

The file is stored in local preferences. Never include an OAuth secret, service account, signing key or user token. Keep private settings under `.local/` and signing material under `.signing/`. Do not attach personal activity exports or screenshots to public issues.

## Build from source

Use Flutter with Dart 3.13.3 or compatible 3.x, plus the native toolchain for your target. Check `flutter doctor` first.

```sh
flutter pub get
flutter analyze
flutter test
flutter run -d macos
```

- **Android** — Supply your own `.signing/driftboard.p12` with alias `driftboard` and matching store and key password in `.signing/android.password`. Run `flutter build apk --release` or `flutter build appbundle --release`.
- **macOS** — Run `flutter build macos --release`. Install Pillow and dmgbuild in a Python virtual environment, then run `python tool/release/theme.py` and `dmgbuild -s tool/release/dmg.py Driftboard Driftboard.dmg`.
- **Linux** — Build on x86-64 Linux with GTK 3 and libsecret development packages. Run `flutter build linux --release` then `bash tool/release/package-deb.sh build/linux/x64/release/bundle`.
- **iOS** — Register the bundle ID with Google. Create the ignored `ios/Flutter/Private.xcconfig` using the values below. Open `ios/Runner.xcworkspace`, select your team, match the bundle ID and run on your device. Use the same web client ID in the JSON and Xcode. Apple Screen Time extensions require separate entitlements.

```xcconfig
GOOGLE_IOS_CLIENT = YOUR_IOS_CLIENT_ID
GOOGLE_SERVER_CLIENT = YOUR_WEB_CLIENT_ID
GOOGLE_REVERSE_CLIENT = YOUR_REVERSED_IOS_CLIENT_ID
```

## GitHub Actions releases

GitHub Actions runs `flutter analyze` for pull requests and pushes to `main`. Push a version tag such as `v1.0.2` to build Android APK/AAB, an Ubuntu 22.04 compatible amd64 DEB, a macOS DMG and an unsigned iOS developer IPA. GitHub publishes the packages and SHA256SUMS as a Release. You can also start the release workflow manually and enter a version. Public repositories receive free standard GitHub Actions minutes.

Android release builds use a temporary signing key when no signing secrets are configured. That keeps the APK installable for evaluation, while updates signed by a new temporary key cannot replace an earlier install. For ongoing distribution, add repository Actions secrets `ANDROID_KEYSTORE_BASE64` (the Base64 encoded PKCS#12 keystore) and `ANDROID_KEYSTORE_PASSWORD` (the keystore password) using the same alias and key as prior releases. Keep that key backed up. The iOS IPA is unsigned and uses placeholder Google callback values. macOS is ad hoc signed and unnotarized. These artifacts are not store-ready releases.

To create a release after merging changes, update the version in `pubspec.yaml`, push the matching `vX.Y.Z` tag, then review the build in the repository Actions tab. A failed platform build prevents the release job from publishing partial assets.

## Privacy and tracking

Android reads available usage history. Desktop tracking samples the active window while Driftboard runs. iPhone Shortcuts require separate open and close automations for each selected app and sync daily totals. They cannot recover earlier iPhone activity. Background refresh timing depends on the OS.

Global sharing is opt-in. Accepted friends and group members may see more detail. Review the [user guide](docs/guide.md) before joining a group. It covers reporting, sharing, pairing, streaks, iPhone setup and emulator tests.

## Contributing

Use synthetic data and the Firebase emulator for tests. Include your OS, Flutter version and reproduction steps. Run analysis and tests before opening a pull request. Bundled fonts retain their licenses under [assets/type](assets/type).

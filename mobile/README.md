# Lab Manager mobile alpha

Android and iOS companion apps with the desktop's dark gray/green styling, responsive phone/tablet navigation, SVG device icons, grouped list/grid views, account-scoped devices and notes, OS-aware reviewed commands, and embedded SSH terminals.

## Included

- Encrypted local accounts and inventories. AES-256-GCM protects the vault; its random key stays in Android secure storage / iOS Keychain. Password and recovery-answer verifiers use salted PBKDF2-HMAC-SHA256 (210,000 iterations). Two security questions support local password reset. Automatic sign-in is optional.
- Optional per-account Face ID / fingerprint sign-in uses the phone's native biometric prompt. Enable it under Settings → Security after password sign-in and enroll biometrics in the OS first. Password fallback remains available; enabling biometrics clears automatic sign-in. Recovery disables biometrics until re-enabled. No facial images or fingerprints are stored by Lab Manager.
- An interactive first-use tour spotlights real controls for newly registered users: search, view switching, Add Device, Monitoring, Terminals, Settings and Profile. It advances through real actions, pauses while forms are open, and never creates example inventory or runs commands. Replay from the route icon beside Help's close button. Five SVG portrait avatars are available during registration.
- Devices: add one/many IPs, edit OS/icon/ports/SSH account, groups/tags/notes, search, pagination, browser links and removal confirmation.
- Foreground reachability monitoring: TCP web/SSH checks, online/offline badges, sampled availability and bounded check-duration history. Checks pause in the background. These are service reachability checks, not authenticated HTTP health or continuous uptime.
- Optional foreground SSH host metrics: CPU, memory, system disk, uptime, and received/sent traffic rates for Linux/UniFi, Windows, and macOS. iDRAC uses read-only RACADM temperature, power, and fan readings. Monitoring’s gear opens SSH username/port, password/key and collection settings. Enable collection, save credentials in the encrypted account vault, and confirm the fingerprint directly in Monitoring. Tap Refresh checks to retry. Terminal and Monitoring share the trusted fingerprint for the same host and port in this account. Missing readings and counter resets appear as gaps; offline hosts skip SSH and backgrounding cancels collectors. Histories are bounded to 120 samples per device in the current session.
- Private IPv4 subnet discovery checks ports 22/80/443/8006; the user must select discovered devices before saving.
- Desktop `LMQR1` QR transfer: multipart collection, bounded decompression, validation and confirmation before import. JSON backups can also be imported/exported. Imports are snapshots, not live sync. Credentials and desktop account files never transfer.
- SSH password or private-key authentication, optional encrypted credential saving, first-use host fingerprint confirmation and changed-key blocking. ANSI/VT terminal rendering, multiple tabs, copy/paste, arrow/Tab/Escape/Ctrl+C/Ctrl+X touch controls. Tabs close on sign-out. Finish commands before backgrounding the app; mobile OSes may suspend network sessions.

## Platform limits

This first mobile alpha does not provide a local Android/iOS system shell, background host collectors, persistent hardware history, desktop command history/undo, or app-store/self-update distribution. Desktop monitoring settings and reminders remain in imported device records but do not schedule background mobile work. Current terminals disconnect when the app is backgrounded; reconnect when returning. Imported icons are supported; new icon/photo import and local reminder notifications are not included yet. Five built-in profile avatars are available.

## Build

Use Flutter **3.47.4** / Dart 3.13.3. `flutter pub get`, `flutter analyze`, `flutter test`.

- Android: `flutter build apk --release`. Minimum SDK 24, target SDK 36. The initial APK uses Flutter's development signing configuration and is a **test build**, not a production/store release. Its CI-generated development key is not a persistent release identity; a later test build may require uninstalling the old one. Export backups first. Configure a persistent private signing key before public distribution. Emulator profiles also have separate storage: switching profiles does not migrate or delete accounts. Keep the same profile and signing identity for updates; use the in-app export to move device inventories.
- iOS 15+: on a Mac, use `flutter build ios --release --no-codesign` for an **unsigned device app** that requires Apple Developer signing and provisioning before physical-device installation. Use `flutter build ios --simulator --debug` for the simulator app. Keep simulator signing enabled so the app can access the Keychain. Open `ios/Runner.xcworkspace` to configure a team for physical-device builds.

The **Android and iOS builds** GitHub Actions workflow creates a verified test-signed APK and unsigned/simulator app ZIPs, with SHA-256 checksums. It does not publish to Google Play, TestFlight or the App Store.

Android backup/restore of app-private data is disabled because encrypted files without their hardware-protected vault key are not portable. Back up devices using the in-app export. Key loss does not cause existing vault files to be overwritten.

Apache License 2.0. Source and icon license texts are bundled in assets. Flutter includes third-party package notices in its license registry.

## Go Pro

On Google Play, configure Go Pro as a non-consumable one-time product with ID `com.exenreco.labmanager.go_pro` and U.S. price **$9.99**. A verified Go Pro purchase unlocks unlimited devices. Remove Ads has its own product and purchase entitlement.

## AdMob banners

Google Mobile Ads Flutter plugin 9.2.0 displays adaptive banners below the Devices search/actions row, below the Monitoring heading, and above the terminal tabs (also on empty Monitoring/Terminal pages). Slots appear only after an ad loads; loading, failed and timed-out requests leave no blank ad area. They never overlay terminal output or the footer and are removed when the keyboard is open. Ads are disposed when leaving a page or backgrounding the app. No inventory, host addresses, notes, usernames, credentials or terminal content are supplied in ad requests. Requests explicitly use non-personalized ads.

Android application ID: `ca-app-pub-9696662815161119~9162622145`; banner unit: `ca-app-pub-9696662815161119/1294198429`.
iOS application ID: `ca-app-pub-9696662815161119~8075616237`; banner unit: `ca-app-pub-9696662815161119/3807012828`.

Normal release builds use the supplied production units. Debug builds always use Google's dedicated test units. GitHub Actions prerelease packages explicitly use `--dart-define=LAB_MANAGER_TEST_ADS=true`; use the same flag for locally tested release builds. Never click a live ad to test the integration.

The UMP consent information update runs once per app launch after local sign-in. SDK initialization and banner requests wait until the consent form completes and `canRequestAds()` returns true. After a consent network error, UMP alone determines whether an existing consent decision permits requests; the app never infers consent itself. If UMP does not permit requests, the workspace remains usable without ads. Settings → Security exposes Advertising privacy choices when UMP requires that entry point; opening it removes existing banners before choices can change. The app does not request ATT permission or implement IDFA tracking. A banner load times out after 20 seconds; requests are not retried in a tight loop. DNS/ad-blocking filters must allow Google consent and advertising services for ads to load; the app does not bypass those filters.

Before distributing a live-ad build, configure and publish privacy messages for **both** application IDs in AdMob → Privacy & messaging, using the published Lab Manager privacy-policy URL. Review and publish the updated policy draft at `dist/privacy-policy-admob-review.html`: the previous policy states there are no ads. Update Google Play Data safety and Apple App Privacy disclosures for the Google SDK's processing; non-personalized ads still process network/device/ad-interaction data. This implementation does not configure mediation adapters. `SKAdNetworkItems` includes the 50 Google and buyer identifiers from Google's current iOS setup guide. Review this list when updating SDKs or adding mediation.

References: https://developers.google.com/admob/flutter/quick-start, https://developers.google.com/admob/flutter/banner, https://developers.google.com/admob/flutter/privacy, https://support.google.com/admob/answer/6275345.

## ChromeOS and Desktop Android

The Android app detects Chromebook ARC capabilities or `android.hardware.type.pc` through a native platform channel. These devices use desktop navigation with inline labels, a pinned/hover sidebar, a workspace toolbar and footer, labeled collection actions, responsive device tables and right-side editors. Profile, notifications and help open as compact frosted panels. Narrow windows reduce controls and table columns; Actions remain available. Phones and tablets retain their mobile layout. Android ads, consent, the permanent Remove Ads purchase and restore remain active in desktop mode.

The terminal uses hardware keyboard input in desktop mode. For Desktop AVD testing, set `hw.keyboard=yes` in the AVD profile before cold booting; disabling that setting prevents the emulator from forwarding the PC keyboard. Android's window caption supplies minimize/maximize/close. This is the Android app in desktop mode; Android sandbox and foreground monitoring limits still apply.

### Google Play closed-testing reviewer access

The Android preview workflow enables `LAB_MANAGER_REVIEW_ACCOUNT=true`. The
reviewer signs in through the ordinary password form using the credential stored
privately in Play Console. Only a PBKDF2 verifier is compiled into the app; the
password is kept outside source control. A successful first sign-in creates an
empty, persistent, encrypted local account. It never replaces an existing account
with the same name or reads another account's devices or credentials. Unlimited
devices and ad removal apply only while that reviewer account is signed in.
Deleting it removes its workspace; signing in again starts empty. Recovery
questions are not configured for this provisioned account. Normal registration,
biometrics, purchases and account isolation are unchanged.

Production builds must omit `LAB_MANAGER_REVIEW_ACCOUNT`. To verify the private
release credential locally, run `flutter test --dart-define-from-file=../release-private/play-review/test-defines.json`.
The define file is ignored and must never be committed or included in an artifact.

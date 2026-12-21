# Changelog

## 0.1.0-alpha.6

- Added first-use SSH fingerprint verification in Monitoring for passwords and SSH keys on desktop and mobile. Background checks remain strict.
- Removed private macOS window blur APIs from the desktop windowing dependency.
- Increased the mobile build number to 4.

## 0.1.0-alpha.5 — December 10, 2026

### Added
- Windows installer offers an optional download of missing OpenSSH Client, desktop shortcut, and startup options, with mandatory terms acceptance.
- Published account-deletion instructions and four genuine Android store screenshots.
- Persistent, isolated reviewer sign-in for Android closed testing, with account-scoped full feature access.

### Changed
- Google Play Alpha uses Android version 0.1.0 (3); the closed-testing submission includes privacy, deletion, advertising and reviewer-access declarations.
- Release packaging derives its version from Cargo.toml and publishes an explicit asset list with matching SHA-256 checksums.

### Security
- Patched serde_json and url to resolve four RustSec advisories. Remaining informational dependency notices are documented in packaging/SECURITY_REVIEW.md.

## 0.1.0-alpha.4 — 2026-12-05

- Added Go Pro purchase and restore flows across Apple platforms, Android, and Windows. Go Pro unlocks unlimited devices where available.
- Added a sandboxed native Mac App Store target and improved the macOS toolbar and device empty state.
- Enabled iOS Simulator signing so local accounts can use the simulator Keychain.

## 0.1.0-alpha.1 — 2026-11-25

### Added
- First Windows x64 installer and portable prerelease, Authenticode-signed with a self-signed test publisher certificate.
- Installer prerelease terms and optional launch at Windows sign-in.
- Settings update panel with manual checks, opt-in background checks/downloads, GitHub SHA-256 verification, and explicit installation.
- Device inventory, network discovery, monitoring, embedded SSH/local terminals, encrypted local accounts, backups, and mobile transfer codes.

### Changed
- Project license is now Apache 2.0. Third-party component licenses remain unchanged.

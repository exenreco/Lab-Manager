Lab Manager 0.1.0 Alpha 5 prerelease — Windows and Android.

### What changed
- Windows setup requires acceptance of the terms and offers a desktop shortcut and optional startup at sign-in.
- If Windows OpenSSH Client is missing, setup offers to download it through Windows Update with administrator approval. It does not install an SSH server or change firewall rules.
- Android 0.1.0 (3) includes persistent, isolated reviewer sign-in for Google Play closed testing. Other local accounts retain their own devices, credentials and purchase entitlements.
- Added the account-deletion document, store feature graphic and four genuine Android screenshots using documentation-only addresses.
- Google Play closed-testing Alpha was submitted for review for swaptest-testers@googlegroups.com. Approval and test availability are controlled by Google Play.

- Patched serde_json and url for four RustSec advisories; the final Rust audit reports no known vulnerabilities. Informational maintenance/yank notices are documented in packaging/SECURITY_REVIEW.md.

### Downloads
- Windows x64: installer and portable ZIP, freshly built for Alpha 5.
- Android: preview APK and the signed Play upload bundle for version 0.1.0 (3). The Android binaries come from verified CI run 48623974248 (mobile source commit 16f814c); the mobile sources are unchanged in this release commit.
- Linux, macOS and iOS binaries are not rebuilt for this release. Earlier platform packages remain on their corresponding releases; this source tree continues to support them.
- Privacy policy, terms and account-deletion HTML documents are attached.

### Installation and data
Windows 10/11 x64. Optional OpenSSH installation requires Windows Update access and an administrator prompt. Existing encrypted local data is preserved by upgrades; back up inventory before updating. The portable app keeps data alongside its executable. The Android APK is a test-signed sideload preview; its signing identity may differ from an older preview. Prefer the Google Play closed-test build when available, and export a backup before changing installation channels.

### Signing and verification
Windows packages use the previously authorized **self-signed prerelease certificate**, which is not a publicly trusted publisher certificate. The public certificate and SHA-256 checksums are provided. Private keys and reviewer passwords are excluded. The Android Play bundle uses the existing persistent upload key. Verify downloaded files against SHA256SUMS.txt.

### Known limits
This is an experimental prerelease under Apache-2.0. Monitoring runs while the app is open; backgrounding may disconnect SSH. Server metrics require compatible hosts, configured credentials and verified host fingerprints. Android does not provide a local system shell. Preview Android builds use test ads. Review administrative commands and keep backups.

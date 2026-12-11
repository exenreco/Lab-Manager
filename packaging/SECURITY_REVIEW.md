# Alpha 5 dependency review

Reviewed December 10, 2026 with cargo-audit 0.23.0 and the current RustSec database.
The final Cargo.lock audit reports **zero known vulnerabilities**.

## Patched before release

- serde_json 1.0.154 -> 1.0.157: RUSTSEC-2026-0649, RUSTSEC-2026-0650 and RUSTSEC-2026-0659. See the upstream [RawValue validation issue](https://github.com/serde-rs/json/issues/1382), [Value stack-overflow issue](https://github.com/serde-rs/json/issues/1383), and [map-key error issue](https://github.com/serde-rs/json/issues/1364).
- url 2.5.8 -> 2.5.9, including form_urlencoded 1.2.3: RUSTSEC-2026-0592. See the [upstream origin handling fix](https://github.com/servo/rust-url/pull/1186).

## Informational warnings retained

These are maintenance/yank notices, not vulnerabilities reported by this audit.
No warnings are suppressed in the audit command. Review owner: project maintainer.
Review by January 10, 2027.

| Dependency | Notice | Decision |
| --- | --- | --- |
| paste 1.0.15 | RUSTSEC-2024-0436, unmaintained | Existing UI stack; replacement needs a tested dependency migration. |
| ttf-parser 0.25.1 | RUSTSEC-2026-0192, unmaintained | Existing font stack; defer framework migration beyond this patch release. |
| zbus_names 3.0.0 / 4.3.5 | RUSTSEC-2026-0371, unmaintained | Existing Linux D-Bus dependency; upstream migration changes APIs. No new Linux binaries are attached. |
| zvariant 4.2.0 / 5.15.1 | RUSTSEC-2026-0370, unmaintained | Same D-Bus migration. |
| zvariant_derive 4.2.0 / 5.15.1 | RUSTSEC-2026-0372, unmaintained | Same D-Bus migration. |
| pin-project-lite 0.2.17 | Registry yank | Locked checksums retained; no vulnerability reported. Review replacement compatibility separately. |
| serde / serde_core / serde_derive 1.0.229 | Registry yanks | Locked checksums retained; no vulnerability reported. Serialization and account isolation tests pass; review replacement compatibility separately. |

## Validation and limits

Rust tests, strict Clippy and installer packaging are rerun against the patched lockfile. Installer smoke checks cover install, startup opt-in/out, uninstall and data retention in a guarded test directory. The OpenSSH download path compiles but was not exercised on a clean Windows machine missing that capability. Windows signing uses the previously authorized self-signed prerelease certificate.

This review covers Rust dependencies. Android binaries were built and verified by CI run 48623974248 from mobile source commit 16f814c; the mobile source is unchanged by this release's desktop dependency patches. The Google Play closed-testing submission is separate from this GitHub prerelease.

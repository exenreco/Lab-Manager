# Remove Ads

Mobile has a permanent, non-consumable `com.exenreco.labmanager.remove_ads` purchase. The requested US
base price is USD 9.99. The UI displays the store's localized price, never a
hard-coded fallback price. It removes banners from Devices, Monitoring and
Terminals; no other features are restricted. Purchases restore using the same
platform store account, independently of local Lab Manager accounts. Android
and iOS purchases do not transfer between stores.

## Store configuration

- Android Play package: `com.lab_manager` (reserved by the supplied Play app record).
- Android emulator/preview package: `com.exenreco.labmanager.mobile`, preserving existing local data.
- Play Console app: `4974961958833291606`, developer `7621053881343264068`.
- [Android product](https://play.google.com/console/u/0/developers/7621053881343264068/app/4974961958833291606/one-time-products/sku/com.exenreco.labmanager.remove_ads):
  `permanent` Buy option Active, backwards compatible, USD 9.99 US price and
  localized prices in 174 countries/regions. Multi-quantity is disabled.
- iOS bundle: `com.exenreco.labmanager.mobile`, registered to team `PBA93F33RM`.
- iOS listing name: `Lab Manager: Home Lab` (the original name is unavailable).
- [iOS app record](https://appstoreconnect.apple.com/apps/6841198857/distribution).
- [iOS purchase draft](https://appstoreconnect.apple.com/apps/6841198857/distribution/iaps/6841199515):
  Non-Consumable, USD 9.99 base price, English (U.S.) display metadata and
  availability and a purchase-panel review screenshot saved. Remains Prepare
  for Submission; requires submission with the first signed app version.
- Product ID on both stores: `com.exenreco.labmanager.remove_ads`.
- Display name: `Remove Ads`.
- Description: `Permanently remove banner ads from Devices, Monitoring and Terminals. One-time purchase; no subscription.`
- Apple type: Non-Consumable. Google type: One-time product, permanent purchase.

Play accepted billing-enabled bundle version 1 (0.1.0). The
[internal testing release](https://play.google.com/console/u/0/developers/7621053881343264068/app/4974961958833291606/tracks/4701581784202884820/releases/1/prepare)
is saved as a draft and has not been rolled out. The mobile workflow produces
APK and AAB previews with Billing permission. Preview bundles require release
upload signing before uploading to Play. Store release, payment agreements and
app review are separate store steps.
Never buy the production product to test it: use Play license testers/internal
testing and Apple sandbox/StoreKit testing.

The AAB workflow sets `LAB_MANAGER_PLAY_BUNDLE=true` to select the existing Play
package. The APK build omits that environment flag. Native receipt verification
compares the signed package name against Android's actual runtime package, so
both distributions verify their own receipts without sharing local vaults.

Use `scripts/sign-android-bundle.ps1 -Bundle <preview.aab>` to replace the CI
preview signature with a persistent upload identity. The private PKCS12 key and
its Windows-user-protected password stay in ignored `release-private/android-upload`.
Keep a secure backup and export the password securely before moving build
machines. Only the signed bundle and public certificate may be uploaded; never
commit or upload the private key or its password. This upload key is separate
from Google's app-signing key and the emulator's development identity.

The review screenshot is rendered from the tested shared Flutter purchase panel
at 1170 × 2532, using mock store data with the configured USD 9.99 price. Review
notes explicitly identify this render. To regenerate it from `mobile`, run
`flutter test --dart-define=LAB_MANAGER_CAPTURE_REVIEW=true --dart-define=LAB_MANAGER_REVIEW_FONT=<Roboto TTF path> test/purchases_test.dart`.
Normal tests retain the narrow 320-pixel layout and do not write images.

The 28 mobile tests and native package builds pass. Purchases and restore have
automated mock-store coverage; real store transactions have not been performed.
End-to-end store testing requires a released Play testing build with license
testers, or an appropriately signed iOS sandbox build. Current iOS packages are
intentionally unsigned, as requested.

## Verification and lifecycle

Flutter's official `in_app_purchase` plugin handles the native store purchase UI.
Pending/canceled/failed transactions do not grant entitlement. Only the known
product is accepted. Verified purchases are delivered before acknowledgement;
failed acknowledgement retries from unfinished transactions or ownership queries.
The product is never consumed.

Android verifies Play's original signed purchase JSON with the public RSA licensing
key read from this app's Monetization setup. Native code also checks the package,
product, purchased state and nonempty token. Secure storage caches that signed
receipt, not a trusted boolean; signatures are checked again after restart.
iOS uses StoreKit 2 `currentEntitlements`, whose native implementation excludes
unverified transactions and revoked purchases. No receipt is imported from a
backup or desktop transfer.

Ownership is checked on launch, resume, manual Check store and Restore purchases.
A successful empty ownership response removes the entitlement. Temporary store
failures retain previously verified ownership. Android refunds cannot be detected
while offline; this local-only design has no instant server refund notifications.
For stronger fraud protection and immediate refund processing, add a trusted
Google Play Developer API verification backend and real-time developer
notifications. Never embed service-account credentials in the app.

Confirmed ownership suppresses ad initialization on launch, removes mounted
banners and prevents further requests. Consent rules still apply to free users.
The Privacy policy settings panel remains unchanged.

References: [Flutter billing plugin](https://pub.dev/packages/in_app_purchase),
[Google verification guidance](https://developer.android.com/google/play/billing/security),
[Apple current entitlements](https://developer.apple.com/documentation/storekit/transaction/currententitlements).

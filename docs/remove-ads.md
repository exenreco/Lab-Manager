# Remove Ads

Mobile has a permanent, non-consumable `com.exenreco.labmanager.remove_ads` purchase. The requested US
base price is USD 9.99. The UI displays the store's localized price, never a
hard-coded fallback price. It removes banners from Devices, Monitoring and
Terminals; no other features are restricted. Purchases restore using the same
platform store account, independently of local Lab Manager accounts. Android
and iOS purchases do not transfer between stores.

## Store configuration

- Android package: `com.exenreco.labmanager.mobile`.
- Play Console app: `4974961958833291606`, developer `7621053881343264068`.
- iOS bundle: `com.exenreco.labmanager.mobile`, registered to team `PBA93F33RM`.
- iOS listing name: `Lab Manager: Home Lab` (the original name is unavailable).
- Product ID on both stores: `com.exenreco.labmanager.remove_ads`.
- Display name: `Remove Ads`.
- Description: `Permanently remove banner ads from Devices, Monitoring and Terminals. One-time purchase; no subscription.`
- Apple type: Non-Consumable. Google type: One-time product, permanent purchase.

Play requires an uploaded billing-enabled build before product creation. The
mobile workflow produces APK and AAB previews with Billing permission. Preview
bundles require release upload signing before uploading to Play. Store activation,
availability, payment agreements and app review are separate store steps.
Never buy the production product to test it: use Play license testers/internal
testing and Apple sandbox/StoreKit testing.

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

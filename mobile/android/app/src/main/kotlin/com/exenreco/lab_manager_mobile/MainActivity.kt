package com.exenreco.labmanager.mobile

import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import android.util.Base64
import org.json.JSONObject
import java.security.KeyFactory
import java.security.Signature
import java.security.spec.X509EncodedKeySpec

class MainActivity : FlutterFragmentActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "lab_manager/platform")
            .setMethodCallHandler { call, result ->
                if (call.method == "isDesktop") {
                    result.success(packageManager.hasSystemFeature("android.hardware.type.pc") ||
                        packageManager.hasSystemFeature("org.chromium.arc") ||
                        packageManager.hasSystemFeature("org.chromium.arc.device_management"))
                } else result.notImplemented()
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "lab_manager/purchases")
            .setMethodCallHandler { call, result ->
                if (call.method != "verifyPlayPurchase") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val data = call.argument<String>("data") ?: ""
                val signature = call.argument<String>("signature") ?: ""
                val productId = call.argument<String>("productId") ?: ""
                result.success(verifyPurchase(data, signature, productId))
            }
    }

    private fun verifyPurchase(data: String, signed: String, productId: String): Boolean {
        return try {
            if (data.isEmpty() || data.length > 32768 || signed.isEmpty()) return false
            if (productId != "com.exenreco.labmanager.remove_ads" &&
                productId != "com.exenreco.labmanager.go_pro") return false
            // Public licensing key from this app's Play Console (not a secret).
            val publicKey = "MIIBIjANBgkqhkiG9w0BAQEFAAOCAQ8AMIIBCgKCAQEA3/VpF2daHPHI0kGviVS/ty8X5qUrUjEfzezxb1xVuwcyo1gv2ZHCwuSR+RhnQwy1Opl0x88NaR5Mswffl6um21Oiv4PpdQcLXJWqGc8ue81+xYo9U/pCAJEU+aGGqPhSrorCsh154ID7RlaR18ZykgDlbfyD9XBvivqP8GA6iXi6pD9yK9tWeI9SkXTMIcdBPU3T9ZmvM3exWJKc7C0FxDcDpm54aII3c2chgAeCauNqniTBD40rZnPLwUNc8xRjjNq2alWy5aUJf3Ln8A4qjcwxJKqv86cnmi0vN6stfPcbUXqD80bkcHfxstMZUYaoSzWSzXv7Mh7jP3KpV+p2vQIDAQAB"
            val key = KeyFactory.getInstance("RSA").generatePublic(
                X509EncodedKeySpec(Base64.decode(publicKey, Base64.DEFAULT)))
            val verifier = Signature.getInstance("SHA1withRSA")
            verifier.initVerify(key)
            verifier.update(data.toByteArray(Charsets.UTF_8))
            if (!verifier.verify(Base64.decode(signed, Base64.DEFAULT))) return false
            val receipt = JSONObject(data)
            receipt.optString("packageName") == packageName &&
                receipt.optString("productId") == productId &&
                receipt.optInt("purchaseState", -1) == 0 &&
                receipt.optString("purchaseToken").isNotEmpty()
        } catch (_: Exception) {
            false
        }
    }
}

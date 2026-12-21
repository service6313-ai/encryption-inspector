import glob
import os
import re

KOTLIN_CHANNEL = """package __PKG__

import android.content.Context
import android.os.Build
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject
import java.nio.charset.StandardCharsets
import java.security.KeyFactory
import java.security.KeyPairGenerator
import java.security.KeyStore
import java.security.MessageDigest
import java.security.PrivateKey
import java.security.SecureRandom
import java.security.Signature
import java.security.spec.ECGenParameterSpec
import java.security.spec.X509EncodedKeySpec
import java.text.SimpleDateFormat
import java.util.Locale
import java.util.TimeZone
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

class LicensingChannel(private val context: Context) : MethodChannel.MethodCallHandler {
    companion object {
        const val CHANNEL = "com.aclassmarine.inspector/licensing"
        private const val ANDROID_KEYSTORE = "AndroidKeyStore"
        private const val DEVICE_KEY_ALIAS = "sti_device_identity_v1"
        private const val STORAGE_KEY_ALIAS = "sti_storage_aes_v1"
        private const val PREFS_NAME = "sti_license_vault"
        private const val KEY_ENC_TOKEN = "enc_token"
        private const val KEY_ENC_LAST_SEEN = "enc_last_seen"
        private const val TOKEN_PREFIX = "STI1"
        private const val ROLLBACK_GRACE_MS = 24L * 60L * 60L * 1000L

        fun register(context: Context, messenger: BinaryMessenger) {
            MethodChannel(messenger, CHANNEL).setMethodCallHandler(LicensingChannel(context))
        }
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        try {
            when (call.method) {
                "getDeviceIdentity" -> result.success(getDeviceIdentity())
                "checkStoredLicense" -> {
                    val ownerPub = call.argument<String>("ownerPubKeySpkiB64") ?: ""
                    val productId = call.argument<String>("productId") ?: ""
                    result.success(checkStoredLicense(ownerPub, productId))
                }
                "activateLicense" -> {
                    val token = call.argument<String>("token") ?: ""
                    val expectedSerial = call.argument<String>("expectedSerial") ?: ""
                    val ownerPub = call.argument<String>("ownerPubKeySpkiB64") ?: ""
                    val productId = call.argument<String>("productId") ?: ""
                    result.success(verifyAndStoreLicense(token, expectedSerial, ownerPub, productId, saveOnValid = true))
                }
                "clearStoredLicense" -> {
                    context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE).edit().clear().apply()
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        } catch (e: Exception) {
            result.error("LICENSING_ERROR", e.message ?: "Unexpected licensing error", null)
        }
    }

    private fun ensureDeviceKeyPair() {
        val ks = KeyStore.getInstance(ANDROID_KEYSTORE).apply { load(null) }
        if (!ks.containsAlias(DEVICE_KEY_ALIAS)) {
            val kpg = KeyPairGenerator.getInstance(KeyProperties.KEY_ALGORITHM_EC, ANDROID_KEYSTORE)
            val spec = KeyGenParameterSpec.Builder(
                DEVICE_KEY_ALIAS,
                KeyProperties.PURPOSE_SIGN or KeyProperties.PURPOSE_VERIFY
            )
                .setAlgorithmParameterSpec(ECGenParameterSpec("secp256r1"))
                .setDigests(KeyProperties.DIGEST_SHA256)
                .build()
            kpg.initialize(spec)
            kpg.generateKeyPair()
        }
    }

    private fun ensureStorageAesKey(): SecretKey {
        val ks = KeyStore.getInstance(ANDROID_KEYSTORE).apply { load(null) }
        val existing = ks.getKey(STORAGE_KEY_ALIAS, null)
        if (existing is SecretKey) return existing
        val kg = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, ANDROID_KEYSTORE)
        val spec = KeyGenParameterSpec.Builder(
            STORAGE_KEY_ALIAS,
            KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT
        )
            .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
            .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
            .setKeySize(256)
            .build()
        kg.init(spec)
        return kg.generateKey()
    }

    private fun encryptAndStore(prefKey: String, plaintext: String) {
        val key = ensureStorageAesKey()
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.ENCRYPT_MODE, key)
        val ct = cipher.doFinal(plaintext.toByteArray(StandardCharsets.UTF_8))
        val blob = Base64.encodeToString(cipher.iv, Base64.NO_WRAP) + ":" +
            Base64.encodeToString(ct, Base64.NO_WRAP)
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .edit().putString(prefKey, blob).apply()
    }

    private fun decryptStored(prefKey: String): String? {
        val blob = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .getString(prefKey, null) ?: return null
        val parts = blob.split(":")
        if (parts.size != 2) return null
        return try {
            val iv = Base64.decode(parts[0], Base64.NO_WRAP)
            val ct = Base64.decode(parts[1], Base64.NO_WRAP)
            val key = ensureStorageAesKey()
            val cipher = Cipher.getInstance("AES/GCM/NoPadding")
            cipher.init(Cipher.DECRYPT_MODE, key, GCMParameterSpec(128, iv))
            String(cipher.doFinal(ct), StandardCharsets.UTF_8)
        } catch (_: Exception) {
            null
        }
    }

    private fun sha256Hex(bytes: ByteArray): String {
        val digest = MessageDigest.getInstance("SHA-256").digest(bytes)
        return digest.joinToString("") { "%02X".format(it) }
    }

    private fun getDeviceIdentity(): Map<String, String> {
        ensureDeviceKeyPair()
        val ks = KeyStore.getInstance(ANDROID_KEYSTORE).apply { load(null) }
        val pubDer = ks.getCertificate(DEVICE_KEY_ALIAS).publicKey.encoded
        val pubB64 = Base64.encodeToString(pubDer, Base64.NO_WRAP)
        val fp = sha256Hex(pubDer)
        val prefix = "STI|".toByteArray(StandardCharsets.UTF_8)
        val combined = ByteArray(prefix.size + pubDer.size)
        System.arraycopy(prefix, 0, combined, 0, prefix.size)
        System.arraycopy(pubDer, 0, combined, prefix.size, pubDer.size)
        val cid = "CUST-" + sha256Hex(combined).substring(0, 8)
        return mapOf(
            "customerId" to cid,
            "fingerprint" to fp,
            "publicKeySpkiB64" to pubB64,
            "deviceModel" to "${Build.MANUFACTURER} ${Build.MODEL}",
            "androidVersion" to "Android ${Build.VERSION.RELEASE} (SDK ${Build.VERSION.SDK_INT})"
        )
    }

    private fun checkStoredLicense(ownerPubSpkiB64: String, productId: String): Map<String, Any> {
        val storedToken = decryptStored(KEY_ENC_TOKEN)
            ?: return mapOf("valid" to false, "message" to "No license stored.")
        return verifyAndStoreLicense(storedToken, "", ownerPubSpkiB64, productId, saveOnValid = false)
    }

    private fun decodeB64Url(s: String): ByteArray {
        return Base64.decode(s, Base64.URL_SAFE or Base64.NO_WRAP or Base64.NO_PADDING)
    }

    private fun proveDevicePossession(licensedPubKeySpkiB64: String): Boolean {
        return try {
            ensureDeviceKeyPair()
            val ks = KeyStore.getInstance(ANDROID_KEYSTORE).apply { load(null) }
            val privKey = ks.getKey(DEVICE_KEY_ALIAS, null) as PrivateKey
            val nonce = ByteArray(32)
            SecureRandom().nextBytes(nonce)

            val signer = Signature.getInstance("SHA256withECDSA")
            signer.initSign(privKey)
            signer.update(nonce)
            val deviceSig = signer.sign()

            val pubDer = Base64.decode(licensedPubKeySpkiB64, Base64.DEFAULT)
            val kf = KeyFactory.getInstance("EC")
            val licensedPub = kf.generatePublic(X509EncodedKeySpec(pubDer))

            val verifier = Signature.getInstance("SHA256withECDSA")
            verifier.initVerify(licensedPub)
            verifier.update(nonce)
            verifier.verify(deviceSig)
        } catch (_: Exception) {
            false
        }
    }

    private fun verifyAndStoreLicense(
        rawToken: String,
        expectedSerial: String,
        ownerPubSpkiB64: String,
        productId: String,
        saveOnValid: Boolean
    ): Map<String, Any> {
        val clean = rawToken.replace(Regex("\\\\s+"), "")
        val parts = clean.split(".")
        if (parts.size != 3 || parts[0] != TOKEN_PREFIX) {
            return mapOf("valid" to false, "message" to "Invalid activation token format (must start with STI1.).")
        }

        val payloadBytes: ByteArray
        val sigBytes: ByteArray
        val json: JSONObject
        try {
            payloadBytes = decodeB64Url(parts[1])
            sigBytes = decodeB64Url(parts[2])
            json = JSONObject(String(payloadBytes, StandardCharsets.UTF_8))
        } catch (_: Exception) {
            return mapOf("valid" to false, "message" to "Corrupted or unreadable license payload.")
        }

        // 1. Verify Owner ECDSA P-256 digital signature
        try {
            val ownerDer = Base64.decode(ownerPubSpkiB64, Base64.DEFAULT)
            val ownerPub = KeyFactory.getInstance("EC").generatePublic(X509EncodedKeySpec(ownerDer))
            val verifier = Signature.getInstance("SHA256withECDSA")
            verifier.initVerify(ownerPub)
            verifier.update(payloadBytes)
            if (!verifier.verify(sigBytes)) {
                return mapOf("valid" to false, "message" to "Invalid digital signature (license forged or tampered).")
            }
        } catch (_: Exception) {
            return mapOf("valid" to false, "message" to "Signature verification failed.")
        }

        val licProductId = json.optString("product_id", "")
        val licCustomerId = json.optString("customer_id", "")
        val licCustomerName = json.optString("customer_name", "")
        val licDevicePub = json.optString("device_pubkey", "")
        val licSerial = json.optString("serial_key", "")
        val licId = json.optString("license_id", "")
        val licType = json.optString("license_type", "")
        val issueDate = json.optString("issue_date", "")
        val expiryDate = json.optString("expiry_date", "")

        // 2. Product ID match
        if (licProductId != productId) {
            return mapOf("valid" to false, "message" to "Product ID mismatch.")
        }

        // 3. Optional serial key cross-check
        if (expectedSerial.isNotEmpty() && !licSerial.equals(expectedSerial, ignoreCase = true)) {
            return mapOf("valid" to false, "message" to "Serial key does not match the signed activation token.")
        }

        // 4. Customer ID match
        val identity = getDeviceIdentity()
        if (licCustomerId != identity["customerId"]) {
            return mapOf("valid" to false, "message" to "Customer ID mismatch. This license belongs to a different device.")
        }

        // 5. One Key = One Device proof-of-possession using Android Keystore private key
        if (!proveDevicePossession(licDevicePub)) {
            return mapOf("valid" to false, "message" to "Device binding failed. This license cannot be used on another phone.")
        }

        // 6. Expiry & clock rollback check
        val nowMs = System.currentTimeMillis()
        val lastSeenStr = decryptStored(KEY_ENC_LAST_SEEN)
        val lastSeenMs = lastSeenStr?.toLongOrNull() ?: 0L
        if (lastSeenMs > 0L && nowMs + ROLLBACK_GRACE_MS < lastSeenMs) {
            return mapOf(
                "valid" to false,
                "clockRollback" to true,
                "message" to "System clock rollback detected. Please restore the correct date/time."
            )
        }

        if (!expiryDate.equals("LIFETIME", ignoreCase = true)) {
            val sdf = SimpleDateFormat("yyyy-MM-dd", Locale.US).apply {
                timeZone = TimeZone.getTimeZone("UTC")
            }
            val expDate = try { sdf.parse(expiryDate) } catch (_: Exception) { null }
            if (expDate == null) {
                return mapOf("valid" to false, "message" to "Invalid expiry date in license.")
            }
            val expEndMs = expDate.time + (24L * 60L * 60L * 1000L) - 1L
            if (nowMs > expEndMs) {
                return mapOf("valid" to false, "message" to "License expired on $expiryDate. Contact owner to renew.")
            }
        }

        if (saveOnValid) {
            encryptAndStore(KEY_ENC_TOKEN, clean)
        }
        if (nowMs > lastSeenMs) {
            encryptAndStore(KEY_ENC_LAST_SEEN, nowMs.toString())
        }

        return mapOf(
            "valid" to true,
            "message" to "License activated and verified offline!",
            "licenseId" to licId,
            "serialKey" to licSerial,
            "customerId" to licCustomerId,
            "customerName" to licCustomerName,
            "licenseType" to licType,
            "issueDate" to issueDate,
            "expiryDate" to expiryDate
        )
    }
}
"""

PROGUARD_RULES = """# Preserve Flutter & offline licensing bridge classes under R8
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.embedding.** { *; }
-keep class **LicensingChannel { *; }
-dontwarn com.google.android.play.core.**
-keep class com.google.android.play.core.** { *; }
"""

matches = glob.glob("android/app/src/main/kotlin/**/MainActivity.kt", recursive=True)
if not matches:
    raise FileNotFoundError("MainActivity.kt not found under android/app/src/main/kotlin/")

main_kt_path = matches[0]
with open(main_kt_path, "r", encoding="utf-8") as f:
    main_kt = f.read()

pkg_match = re.search(r"package\s+([A-Za-z0-9_.]+)", main_kt)
if not pkg_match:
    raise RuntimeError("Could not detect package declaration in MainActivity.kt")
pkg_name = pkg_match.group(1)

channel_path = os.path.join(os.path.dirname(main_kt_path), "LicensingChannel.kt")
with open(channel_path, "w", encoding="utf-8") as f:
    f.write(KOTLIN_CHANNEL.replace("__PKG__", pkg_name))
print(f"Wrote {channel_path} (package {pkg_name})")

if "LicensingChannel.register" not in main_kt:
    new_main = f"""package {pkg_name}

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {{
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {{
        super.configureFlutterEngine(flutterEngine)
        LicensingChannel.register(applicationContext, flutterEngine.dartExecutor.binaryMessenger)
    }}
}}
"""
    with open(main_kt_path, "w", encoding="utf-8") as f:
        f.write(new_main)
    print(f"Patched {main_kt_path} to register LicensingChannel.")

with open("android/app/proguard-rules.pro", "w", encoding="utf-8") as f:
    f.write(PROGUARD_RULES)
print("Wrote android/app/proguard-rules.pro")

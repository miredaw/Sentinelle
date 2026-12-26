package app.veil.veil_client

import android.content.Context
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import java.security.KeyStore
import java.security.SecureRandom
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec
import javax.crypto.spec.SecretKeySpec

/**
 * AES-GCM for the values Dart keeps in SharedPreferences.
 *
 * The data key is random, lives in a preferences file of its own, and is
 * wrapped by a key inside the Android Keystore that cannot be exported. Two
 * layers rather than one because Keystore operations run in secure hardware
 * and are slow by the kilobyte, and the cached server list is many of them.
 */
object SecretBox {
    private const val PREFS = "veil_secrets"
    private const val KEY_WRAPPED = "data_key"
    private const val ALIAS = "veil_secret_box"
    private const val TRANSFORM = "AES/GCM/NoPadding"
    private const val IV_BYTES = 12

    @Volatile private var dataKey: SecretKey? = null

    fun seal(context: Context, plain: String): String =
        encode(encrypt(key(context, create = true)!!, plain.toByteArray(Charsets.UTF_8)))

    fun open(context: Context, sealed: String): String? {
        val k = key(context, create = false) ?: return null
        return String(decrypt(k, decode(sealed)), Charsets.UTF_8)
    }

    @Synchronized
    private fun key(context: Context, create: Boolean): SecretKey? {
        dataKey?.let { return it }
        val prefs = context.applicationContext
            .getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        prefs.getString(KEY_WRAPPED, null)?.let { wrapped ->
            try {
                val raw = decrypt(wrappingKey(), decode(wrapped))
                return SecretKeySpec(raw, "AES").also { dataKey = it }
            } catch (e: Exception) {
                // The Keystore no longer has the key this was wrapped with —
                // what a restored or migrated phone looks like. Nothing sealed
                // under it can ever be read again, so start over when asked to.
                if (!create) return null
            }
        }
        if (!create) return null
        val raw = ByteArray(32).also { SecureRandom().nextBytes(it) }
        // commit, not apply: a value sealed under a key that never reached the
        // disk would be unreadable after the next launch.
        val saved = prefs.edit()
            .putString(KEY_WRAPPED, encode(encrypt(wrappingKey(), raw)))
            .commit()
        check(saved) { "could not store the data key" }
        return SecretKeySpec(raw, "AES").also { dataKey = it }
    }

    private fun wrappingKey(): SecretKey {
        val store = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        (store.getKey(ALIAS, null) as? SecretKey)?.let { return it }
        return KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore").run {
            init(
                KeyGenParameterSpec.Builder(
                    ALIAS,
                    KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT
                )
                    .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                    .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                    .setKeySize(256)
                    .build()
            )
            generateKey()
        }
    }

    /** IV followed by ciphertext and tag. The cipher picks the IV itself. */
    private fun encrypt(key: SecretKey, data: ByteArray): ByteArray {
        val c = Cipher.getInstance(TRANSFORM)
        c.init(Cipher.ENCRYPT_MODE, key)
        check(c.iv.size == IV_BYTES) { "unexpected IV size" }
        return c.iv + c.doFinal(data)
    }

    private fun decrypt(key: SecretKey, data: ByteArray): ByteArray {
        val c = Cipher.getInstance(TRANSFORM)
        c.init(Cipher.DECRYPT_MODE, key, GCMParameterSpec(128, data, 0, IV_BYTES))
        return c.doFinal(data, IV_BYTES, data.size - IV_BYTES)
    }

    private fun encode(b: ByteArray) = Base64.encodeToString(b, Base64.NO_WRAP)
    private fun decode(s: String) = Base64.decode(s, Base64.NO_WRAP)
}

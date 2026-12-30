package com.coolrun.android

import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.net.Uri
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.speech.tts.TextToSpeech
import android.util.Base64
import com.coolrun.core.CoolRunJson
import com.coolrun.core.domain.ClipboardLimits
import kotlinx.serialization.json.addJsonObject
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.contentOrNull
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import kotlinx.serialization.json.put
import kotlinx.serialization.json.putJsonArray
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.IOException
import java.net.HttpURLConnection
import java.net.URL
import java.security.KeyStore
import java.security.MessageDigest
import java.util.Locale
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

class SecretStore(context: Context) {
    private val prefs = context.getSharedPreferences("coolrun_secrets", Context.MODE_PRIVATE)

    private fun key(): SecretKey {
        val keyStore = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        val existing = keyStore.getEntry(KEY_ALIAS, null) as? KeyStore.SecretKeyEntry
        if (existing != null) return existing.secretKey

        val generator = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore")
        generator.init(
            KeyGenParameterSpec.Builder(
                KEY_ALIAS,
                KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT,
            )
                .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                .setKeySize(256)
                .build(),
        )
        return generator.generateKey()
    }

    fun put(name: String, value: String) {
        if (value.isEmpty()) {
            prefs.edit().remove(name).apply()
            return
        }
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.ENCRYPT_MODE, key())
        val ciphertext = cipher.doFinal(value.toByteArray(Charsets.UTF_8))
        val iv = cipher.iv
        val blob = ByteArray(1 + iv.size + ciphertext.size)
        blob[0] = iv.size.toByte()
        System.arraycopy(iv, 0, blob, 1, iv.size)
        System.arraycopy(ciphertext, 0, blob, 1 + iv.size, ciphertext.size)
        prefs.edit().putString(name, Base64.encodeToString(blob, Base64.NO_WRAP)).apply()
    }

    fun get(name: String): String? {
        val encoded = prefs.getString(name, null) ?: return null
        return runCatching {
            val blob = Base64.decode(encoded, Base64.NO_WRAP)
            val ivSize = blob[0].toInt()
            val iv = blob.copyOfRange(1, 1 + ivSize)
            val ciphertext = blob.copyOfRange(1 + ivSize, blob.size)
            val cipher = Cipher.getInstance("AES/GCM/NoPadding")
            cipher.init(Cipher.DECRYPT_MODE, key(), GCMParameterSpec(128, iv))
            String(cipher.doFinal(ciphertext), Charsets.UTF_8)
        }.getOrNull()
    }

    private companion object {
        const val KEY_ALIAS = "coolrun_api_key"
    }
}

class SettingsStore(context: Context) {
    private val prefs = context.getSharedPreferences("coolrun_settings", Context.MODE_PRIVATE)
    private val secrets = SecretStore(context)

    var clipboardLimit: Int
        get() = prefs.getInt("clipboard_limit", ClipboardLimits.ENTRY_LIMIT)
        set(value) = prefs.edit().putInt("clipboard_limit", ClipboardLimits.sanitizedLimit(value)).apply()

    var clipboardRetentionDays: Int
        get() = prefs.getInt("clipboard_retention_days", ClipboardLimits.DEFAULT_MEDIA_RETENTION_DAYS)
        set(value) = prefs.edit()
            .putInt("clipboard_retention_days", ClipboardLimits.sanitizedRetentionDays(value))
            .apply()

    var englishDailyTarget: Int
        get() = prefs.getInt("english_daily_target", 10)
        set(value) = prefs.edit().putInt("english_daily_target", value.coerceIn(1, 200)).apply()

    var aiBaseUrl: String
        get() = prefs.getString("ai_base_url", "https://api.openai.com/v1") ?: "https://api.openai.com/v1"
        set(value) = prefs.edit().putString("ai_base_url", value.trim()).apply()

    var aiModel: String
        get() = prefs.getString("ai_model", "gpt-4o-mini") ?: "gpt-4o-mini"
        set(value) = prefs.edit().putString("ai_model", value.trim()).apply()

    var aiApiKey: String
        get() = secrets.get("ai_api_key") ?: ""
        set(value) = secrets.put("ai_api_key", value.trim())
}

data class SharedImage(
    val fileName: String,
    val width: Int,
    val height: Int,
)

object ClipboardPlatform {
    fun readText(context: Context): String? {
        val manager = context.getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
        val clip = manager.primaryClip ?: return null
        if (clip.itemCount == 0) return null
        return clip.getItemAt(0).coerceToText(context)?.toString()?.takeIf { it.isNotEmpty() }
    }

    fun writeText(context: Context, text: String) {
        val manager = context.getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
        manager.setPrimaryClip(ClipData.newPlainText("CoolRun", text))
    }

    fun saveSharedImage(context: Context, uri: Uri, imagesDir: File): SharedImage? {
        val resolver = context.contentResolver
        val original = runCatching {
            resolver.openInputStream(uri)?.use { BitmapFactory.decodeStream(it) }
        }.getOrNull() ?: return null

        val longest = maxOf(original.width, original.height)
        val scale = if (longest > ClipboardLimits.IMAGE_MAX_PIXEL_DIMENSION) {
            ClipboardLimits.IMAGE_MAX_PIXEL_DIMENSION.toFloat() / longest
        } else {
            1f
        }
        val targetWidth = maxOf(1, (original.width * scale).toInt())
        val targetHeight = maxOf(1, (original.height * scale).toInt())
        val bitmap = if (scale < 1f) Bitmap.createScaledBitmap(original, targetWidth, targetHeight, true) else original

        val out = ByteArrayOutputStream()
        bitmap.compress(Bitmap.CompressFormat.PNG, 100, out)
        val bytes = out.toByteArray()
        val hash = MessageDigest.getInstance("SHA-256")
            .digest(bytes)
            .joinToString("") { "%02x".format(it) }
            .take(24)
        imagesDir.mkdirs()
        val file = File(imagesDir, "$hash.png")
        if (!file.exists()) file.writeBytes(bytes)
        if (bitmap !== original) bitmap.recycle()
        original.recycle()
        return SharedImage(file.name, targetWidth, targetHeight)
    }
}

class TtsSpeaker(context: Context) {
    private val tts = TextToSpeech(context.applicationContext) { }

    fun speak(text: String) {
        tts.setLanguage(Locale.US)
        tts.speak(text, TextToSpeech.QUEUE_FLUSH, null, "coolrun-${System.currentTimeMillis()}")
    }

    fun shutdown() {
        tts.shutdown()
    }
}

data class AiChatMessage(
    val role: String,
    val content: String,
)

class AiService {
    fun complete(
        baseUrl: String,
        model: String,
        apiKey: String,
        messages: List<AiChatMessage>,
    ): String {
        if (baseUrl.isBlank() || model.isBlank()) {
            throw IOException("AI endpoint is not configured")
        }
        val url = baseUrl.trimEnd('/') + "/chat/completions"
        val payload = buildJsonObject {
            put("model", model)
            put("stream", false)
            putJsonArray("messages") {
                messages.forEach { message ->
                    addJsonObject {
                        put("role", message.role)
                        put("content", message.content)
                    }
                }
            }
        }.toString()

        val connection = URL(url).openConnection() as HttpURLConnection
        try {
            connection.requestMethod = "POST"
            connection.connectTimeout = 30_000
            connection.readTimeout = 60_000
            connection.doOutput = true
            connection.setRequestProperty("Content-Type", "application/json")
            if (apiKey.isNotBlank()) {
                connection.setRequestProperty("Authorization", "Bearer $apiKey")
            }
            connection.outputStream.use { it.write(payload.toByteArray(Charsets.UTF_8)) }

            val code = connection.responseCode
            val stream = if (code in 200..299) connection.inputStream else connection.errorStream
            val text = stream?.bufferedReader(Charsets.UTF_8)?.use { it.readText() } ?: ""
            if (code !in 200..299) {
                throw IOException("HTTP $code: ${text.take(300)}")
            }
            val root = CoolRunJson.parseToJsonElement(text).jsonObject
            val content = root["choices"]?.jsonArray?.firstOrNull()
                ?.jsonObject?.get("message")?.jsonObject?.get("content")?.jsonPrimitive?.contentOrNull
            if (content.isNullOrBlank()) {
                throw IOException("Invalid AI response")
            }
            return content
        } finally {
            connection.disconnect()
        }
    }
}

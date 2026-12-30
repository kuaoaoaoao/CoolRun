package com.coolrun.android

import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Matrix
import android.media.ExifInterface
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
import java.io.InputStream
import java.net.HttpURLConnection
import java.net.URI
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

    fun put(name: String, value: String): Boolean {
        if (value.isEmpty()) {
            prefs.edit().remove(name).apply()
            return true
        }
        return runCatching {
            val cipher = Cipher.getInstance("AES/GCM/NoPadding")
            cipher.init(Cipher.ENCRYPT_MODE, key())
            val ciphertext = cipher.doFinal(value.toByteArray(Charsets.UTF_8))
            val iv = cipher.iv
            val blob = ByteArray(1 + iv.size + ciphertext.size)
            blob[0] = iv.size.toByte()
            System.arraycopy(iv, 0, blob, 1, iv.size)
            System.arraycopy(ciphertext, 0, blob, 1 + iv.size, ciphertext.size)
            prefs.edit().putString(name, Base64.encodeToString(blob, Base64.NO_WRAP)).apply()
        }.isSuccess
    }

    fun get(name: String): String? {
        val encoded = prefs.getString(name, null) ?: return null
        return runCatching {
            val blob = Base64.decode(encoded, Base64.NO_WRAP)
            if (blob.size < 2) return null
            val ivSize = blob[0].toInt() and 0xFF
            if (ivSize <= 0 || 1 + ivSize >= blob.size) return null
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
        set(value) {
            secrets.put("ai_api_key", value.trim())
        }

    fun saveAiApiKey(value: String): Boolean = secrets.put("ai_api_key", value.trim())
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

    fun loadThumbnail(file: File, maxDimension: Int = 400): Bitmap? {
        if (!file.exists()) return null
        return runCatching {
            val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
            BitmapFactory.decodeFile(file.absolutePath, bounds)
            if (bounds.outWidth <= 0 || bounds.outHeight <= 0) return null
            val options = BitmapFactory.Options().apply {
                inSampleSize = calculateInSampleSize(bounds.outWidth, bounds.outHeight, maxDimension)
            }
            BitmapFactory.decodeFile(file.absolutePath, options)
        }.getOrNull()
    }

    fun saveSharedImage(context: Context, uri: Uri, imagesDir: File): SharedImage? {
        val resolver = context.contentResolver
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        runCatching {
            resolver.openInputStream(uri)?.use { BitmapFactory.decodeStream(it, null, bounds) }
        }.onFailure { return null }
        if (bounds.outWidth <= 0 || bounds.outHeight <= 0) return null

        val decodeOptions = BitmapFactory.Options().apply {
            inSampleSize = calculateInSampleSize(
                bounds.outWidth,
                bounds.outHeight,
                ClipboardLimits.IMAGE_MAX_PIXEL_DIMENSION,
            )
        }
        val decoded = runCatching {
            resolver.openInputStream(uri)?.use { BitmapFactory.decodeStream(it, null, decodeOptions) }
        }.getOrNull() ?: return null

        val orientation = runCatching {
            resolver.openInputStream(uri)?.use {
                ExifInterface(it).getAttributeInt(
                    ExifInterface.TAG_ORIENTATION,
                    ExifInterface.ORIENTATION_NORMAL,
                )
            }
        }.getOrNull() ?: ExifInterface.ORIENTATION_NORMAL

        val oriented = applyExifOrientation(decoded, orientation)
        if (oriented !== decoded) decoded.recycle()

        var current = scaleToMaxDimension(oriented, ClipboardLimits.IMAGE_MAX_PIXEL_DIMENSION)
        if (current !== oriented) oriented.recycle()

        var bytes = compressPng(current)
        var attempts = 0
        while (bytes.size > ClipboardLimits.IMAGE_BYTE_LIMIT && attempts < 4) {
            val nextWidth = maxOf(1, (current.width * 0.75f).toInt())
            val nextHeight = maxOf(1, (current.height * 0.75f).toInt())
            val shrunk = Bitmap.createScaledBitmap(current, nextWidth, nextHeight, true)
            if (shrunk !== current) current.recycle()
            current = shrunk
            bytes = compressPng(current)
            attempts++
        }

        val finalWidth = current.width
        val finalHeight = current.height
        current.recycle()

        if (bytes.size > ClipboardLimits.IMAGE_BYTE_LIMIT) return null

        val hash = MessageDigest.getInstance("SHA-256")
            .digest(bytes)
            .joinToString("") { "%02x".format(it) }
            .take(24)
        imagesDir.mkdirs()
        val file = File(imagesDir, "$hash.png")
        if (!file.exists()) file.writeBytes(bytes)
        return SharedImage(file.name, finalWidth, finalHeight)
    }

    private fun calculateInSampleSize(width: Int, height: Int, maxDim: Int): Int {
        var sample = 1
        var longest = maxOf(width, height)
        while (longest / 2 >= maxDim) {
            sample *= 2
            longest /= 2
        }
        return sample
    }

    private fun applyExifOrientation(bitmap: Bitmap, orientation: Int): Bitmap {
        val matrix = Matrix()
        when (orientation) {
            ExifInterface.ORIENTATION_ROTATE_90 -> matrix.postRotate(90f)
            ExifInterface.ORIENTATION_ROTATE_180 -> matrix.postRotate(180f)
            ExifInterface.ORIENTATION_ROTATE_270 -> matrix.postRotate(270f)
            ExifInterface.ORIENTATION_FLIP_HORIZONTAL -> matrix.preScale(-1f, 1f)
            ExifInterface.ORIENTATION_FLIP_VERTICAL -> matrix.preScale(1f, -1f)
            ExifInterface.ORIENTATION_TRANSPOSE -> {
                matrix.postRotate(90f)
                matrix.preScale(-1f, 1f)
            }
            ExifInterface.ORIENTATION_TRANSVERSE -> {
                matrix.postRotate(270f)
                matrix.preScale(-1f, 1f)
            }
            else -> return bitmap
        }
        return Bitmap.createBitmap(bitmap, 0, 0, bitmap.width, bitmap.height, matrix, true)
    }

    private fun scaleToMaxDimension(bitmap: Bitmap, maxDim: Int): Bitmap {
        val longest = maxOf(bitmap.width, bitmap.height)
        if (longest <= maxDim) return bitmap
        val scale = maxDim.toFloat() / longest
        val targetWidth = maxOf(1, (bitmap.width * scale).toInt())
        val targetHeight = maxOf(1, (bitmap.height * scale).toInt())
        return Bitmap.createScaledBitmap(bitmap, targetWidth, targetHeight, true)
    }

    private fun compressPng(bitmap: Bitmap): ByteArray {
        val out = ByteArrayOutputStream()
        bitmap.compress(Bitmap.CompressFormat.PNG, 100, out)
        return out.toByteArray()
    }
}

class TtsSpeaker(context: Context) {
    @Volatile
    private var ready = false

    @Volatile
    private var pendingText: String? = null

    private var tts: TextToSpeech? = null

    init {
        tts = TextToSpeech(context.applicationContext) { status ->
            if (status == TextToSpeech.SUCCESS) {
                tts?.setLanguage(Locale.US)
                ready = true
                val queued = pendingText
                pendingText = null
                if (queued != null) {
                    speakNow(queued)
                }
            }
        }
    }

    fun speak(text: String) {
        if (!ready) {
            pendingText = text
            return
        }
        speakNow(text)
    }

    private fun speakNow(text: String) {
        tts?.speak(text, TextToSpeech.QUEUE_FLUSH, null, "coolrun-${System.currentTimeMillis()}")
    }

    fun shutdown() {
        ready = false
        pendingText = null
        tts?.shutdown()
        tts = null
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
        val urlString = baseUrl.trimEnd('/') + "/chat/completions"
        val parsedUri = runCatching { URI(urlString) }.getOrNull()
        val scheme = parsedUri?.scheme?.lowercase(Locale.US)
        if (parsedUri == null || (scheme != "http" && scheme != "https") || parsedUri.host.isNullOrBlank()) {
            throw IOException("Invalid AI base URL")
        }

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

        val connection = URL(urlString).openConnection() as HttpURLConnection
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
            val text = stream?.use { readBoundedUtf8(it, MAX_RESPONSE_BYTES) } ?: ""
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

    private companion object {
        const val MAX_RESPONSE_BYTES = 2 * 1024 * 1024
    }
}

internal const val MAX_BACKUP_BYTES = 20 * 1024 * 1024

internal fun readBoundedUtf8(stream: InputStream, maxBytes: Int): String {
    val out = ByteArrayOutputStream()
    val buffer = ByteArray(8192)
    var total = 0
    while (true) {
        val read = stream.read(buffer)
        if (read <= 0) break
        total += read
        if (total > maxBytes) {
            throw IOException("Stream exceeded maximum size of $maxBytes bytes")
        }
        out.write(buffer, 0, read)
    }
    return out.toString(Charsets.UTF_8.name())
}

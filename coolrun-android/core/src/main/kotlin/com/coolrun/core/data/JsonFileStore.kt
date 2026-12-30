package com.coolrun.core.data

import com.coolrun.core.CoolRunJson
import kotlinx.serialization.KSerializer
import kotlinx.serialization.serializer
import java.io.File
import java.io.FileOutputStream
import java.nio.file.AtomicMoveNotSupportedException
import java.nio.file.Files
import java.nio.file.StandardCopyOption

/**
 * 与 macOS / Avalonia 端一致的原子 JSON 文件存储：线程安全、fsync 落盘并原子替换。
 */
class JsonFileStore<T>(
    private val file: File,
    private val serializer: KSerializer<T>,
) {
    private val lock = Any()

    fun load(): T? = synchronized(lock) {
        if (!file.exists()) return null
        return runCatching {
            CoolRunJson.decodeFromString(serializer, file.readText(Charsets.UTF_8))
        }.getOrNull()
    }

    fun save(value: T) = synchronized(lock) {
        val parent = file.parentFile ?: File(".")
        if (!parent.exists()) parent.mkdirs()
        val encoded = CoolRunJson.encodeToString(serializer, value).toByteArray(Charsets.UTF_8)
        val tmp = File.createTempFile(file.name + ".", ".tmp", parent)
        try {
            FileOutputStream(tmp).use { out ->
                out.write(encoded)
                out.flush()
                runCatching { out.fd.sync() }
            }
            try {
                Files.move(
                    tmp.toPath(),
                    file.toPath(),
                    StandardCopyOption.REPLACE_EXISTING,
                    StandardCopyOption.ATOMIC_MOVE,
                )
            } catch (_: AtomicMoveNotSupportedException) {
                Files.move(
                    tmp.toPath(),
                    file.toPath(),
                    StandardCopyOption.REPLACE_EXISTING,
                )
            }
        } catch (t: Throwable) {
            tmp.delete()
            throw t
        }
    }
}

inline fun <reified T> jsonFileStore(file: File): JsonFileStore<T> = JsonFileStore(file, serializer<T>())

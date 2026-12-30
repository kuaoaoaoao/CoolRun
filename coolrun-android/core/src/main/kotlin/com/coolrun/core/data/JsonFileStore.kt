package com.coolrun.core.data

import com.coolrun.core.CoolRunJson
import kotlinx.serialization.KSerializer
import kotlinx.serialization.serializer
import java.io.File

/**
 * 与 macOS / Avalonia 端一致的原子 JSON 文件存储：先写临时文件再替换。
 */
class JsonFileStore<T>(
    private val file: File,
    private val serializer: KSerializer<T>,
) {
    fun load(): T? {
        if (!file.exists()) return null
        return runCatching {
            CoolRunJson.decodeFromString(serializer, file.readText(Charsets.UTF_8))
        }.getOrNull()
    }

    fun save(value: T) {
        val parent = file.parentFile
        if (parent != null && !parent.exists()) parent.mkdirs()
        val tmp = File(parent, file.name + ".tmp")
        tmp.writeText(CoolRunJson.encodeToString(serializer, value), Charsets.UTF_8)
        if (!tmp.renameTo(file)) {
            file.delete()
            check(tmp.renameTo(file)) { "Failed to replace ${file.absolutePath}" }
        }
    }
}

inline fun <reified T> jsonFileStore(file: File): JsonFileStore<T> = JsonFileStore(file, serializer<T>())

package com.coolrun.core.domain

import com.coolrun.core.model.ClipboardEntry
import com.coolrun.core.model.ClipboardEntryKind
import java.time.Duration
import java.time.Instant

enum class ClipKind {
    LINK, COMMAND, CODE, NUMBER, LONG, IMAGE, FILES, TEXT
}

object ClipboardLimits {
    const val ENTRY_LIMIT = 200
    val HISTORY_LIMIT_OPTIONS = listOf(50, 100, 200, 500, 1000)
    const val DEFAULT_MEDIA_RETENTION_DAYS = 7
    /** 0 表示不自动清理。 */
    val MEDIA_RETENTION_OPTIONS = listOf(1, 7, 30, 90, 0)
    const val TEXT_BYTE_LIMIT = 64 * 1024
    const val IMAGE_MAX_PIXEL_DIMENSION = 1600
    const val IMAGE_BYTE_LIMIT = 8 * 1024 * 1024

    fun sanitizedLimit(value: Int): Int = value.coerceIn(10, 2000)

    fun sanitizedRetentionDays(value: Int): Int = when {
        value < 0 -> DEFAULT_MEDIA_RETENTION_DAYS
        else -> value.coerceAtMost(365)
    }

    fun clampedText(text: String, marker: String = "…"): String {
        val bytes = text.toByteArray(Charsets.UTF_8)
        if (bytes.size <= TEXT_BYTE_LIMIT) return text
        return truncateUtf8Bytes(bytes, TEXT_BYTE_LIMIT) + marker
    }

    internal fun truncateUtf8Bytes(bytes: ByteArray, maxBytes: Int): String {
        if (bytes.size <= maxBytes) return String(bytes, Charsets.UTF_8)
        var end = maxBytes
        while (end > 0 && (bytes[end].toInt() and 0xC0) == 0x80) {
            end--
        }
        return String(bytes, 0, end, Charsets.UTF_8)
    }
}

object ClipClassifier {
    const val SAMPLE_BYTE_LIMIT = 2048

    fun sample(text: String): String {
        val bytes = text.toByteArray(Charsets.UTF_8)
        if (bytes.size <= SAMPLE_BYTE_LIMIT) return text
        return ClipboardLimits.truncateUtf8Bytes(bytes, SAMPLE_BYTE_LIMIT)
    }

    fun kindOf(text: String): ClipKind {
        val byteCount = text.toByteArray(Charsets.UTF_8).size
        if (byteCount == 0) return ClipKind.TEXT

        val sample = sample(text)
        val trimmed = sample.trim()
        if (trimmed.isEmpty()) return ClipKind.TEXT

        val lowered = trimmed.lowercase()
        if (isLink(trimmed, lowered)) return ClipKind.LINK
        if (isCommand(lowered)) return ClipKind.COMMAND
        if (isCode(lowered, byteCount)) return ClipKind.CODE
        if (isNumberLike(trimmed, byteCount)) return ClipKind.NUMBER
        if (byteCount > 480 || newlineCount(sample) > 8) return ClipKind.LONG
        return ClipKind.TEXT
    }

    fun kindOf(entry: ClipboardEntry): ClipKind = when (entry.kind) {
        ClipboardEntryKind.IMAGE -> ClipKind.IMAGE
        ClipboardEntryKind.FILES -> ClipKind.FILES
        ClipboardEntryKind.TEXT -> kindOf(entry.text)
    }

    private fun newlineCount(text: String): Int {
        var count = 0
        for (byte in text.toByteArray(Charsets.UTF_8)) {
            if (byte == 0x0A.toByte()) {
                count++
                if (count > 8) return count
            }
        }
        return count
    }

    private fun firstLine(text: String): String {
        val newline = text.indexOfFirst { it == '\n' || it == '\r' }
        return if (newline >= 0) text.substring(0, newline) else text
    }

    private fun isLink(text: String, lowered: String): Boolean {
        val line = firstLine(text).trim()
        val loweredLine = line.lowercase()
        if (line.contains(' ') && !loweredLine.contains("://")) return false
        val token = line.substringBefore(' ')
        val loweredToken = token.lowercase()
        if (!loweredToken.contains("://") && !loweredToken.startsWith("www.")) return false
        val schemeIndex = loweredToken.indexOf("://")
        if (schemeIndex >= 0) {
            val rest = loweredToken.substring(schemeIndex + 3)
            val host = rest.takeWhile { it != '/' && it != '?' }
            return host.contains('.') || host == "localhost"
        }
        return loweredToken.startsWith("www.")
    }

    private val commandPrefixes = listOf(
        "$ ", "sudo ", "git ", "cd ", "ls ", "rm ", "cp ", "mv ", "mkdir ", "curl ", "wget ",
        "npm ", "pnpm ", "yarn ", "npx ", "node ", "python ", "pip ", "brew ", "docker ",
        "kubectl ", "ssh ", "scp ", "xcodebuild ", "swift ", "grep ", "cat ", "chmod ",
        "defaults write ", "launchctl ", "ffmpeg ", "ollama ",
    )

    private fun isCommand(lowered: String): Boolean {
        val line = firstLine(lowered)
        if (line.isEmpty()) return false
        return commandPrefixes.any { line.startsWith(it) }
    }

    private val codeMarkers = listOf(
        "func ", "import ", "def ", "class ", "struct ", "enum ", "public ", "private ",
        "const ", "return ", "=>", "->", "</", "};", ");", "#include", "select ",
    )

    private fun isCode(lowered: String, byteCount: Int): Boolean {
        if (byteCount < 24) return false
        var markerHits = 0
        for (marker in codeMarkers) {
            if (lowered.contains(marker)) {
                markerHits++
                if (markerHits >= 2) return true
            }
        }
        val hasBraceLine = lowered.contains('{') && lowered.contains('}')
        if (markerHits == 1 && (hasBraceLine || lowered.contains('\n'))) return true
        return hasBraceLine && lowered.contains('\n')
    }

    private val numberAllowed = setOf(
        '0', '1', '2', '3', '4', '5', '6', '7', '8', '9',
        '.', ',', '+', '-', '%', '$', '¥', '€', '£', ':', '／', '/', ' ',
    )

    private fun isNumberLike(text: String, byteCount: Int): Boolean {
        if (byteCount > 40) return false
        if (text.none { it.isDigit() }) return false
        return text.all { numberAllowed.contains(it) }
    }
}

object ClipboardRetention {
    fun retained(source: List<ClipboardEntry>, limit: Int = ClipboardLimits.ENTRY_LIMIT): List<ClipboardEntry> {
        val safeLimit = limit.coerceAtLeast(0)
        val uniqueByKey = LinkedHashMap<String, ClipboardEntry>()
        for (entry in source.sortedBy { parseInstant(it.copiedAt) }) {
            val key = entry.dedupeKey
            val existing = uniqueByKey[key]
            if (existing != null) {
                uniqueByKey[key] = existing.copy(
                    text = entry.text,
                    copiedAt = if (parseInstant(entry.copiedAt) > parseInstant(existing.copiedAt)) entry.copiedAt else existing.copiedAt,
                    isPinned = existing.isPinned || entry.isPinned,
                    imageFileName = entry.imageFileName ?: existing.imageFileName,
                    imageWidth = entry.imageWidth ?: existing.imageWidth,
                    imageHeight = entry.imageHeight ?: existing.imageHeight,
                    filePaths = entry.filePaths ?: existing.filePaths,
                )
            } else {
                uniqueByKey[key] = entry
            }
        }

        val retained = uniqueByKey.values.sortedWith(::compareEntries).toMutableList()
        while (retained.size > safeLimit) {
            val oldestUnpinnedIndex = retained.indexOfLast { !it.isPinned }
            if (oldestUnpinnedIndex >= 0) {
                retained.removeAt(oldestUnpinnedIndex)
            } else {
                retained.removeAt(retained.lastIndex)
            }
        }
        return retained
    }

    fun precedes(lhs: ClipboardEntry, rhs: ClipboardEntry): Boolean = compareEntries(lhs, rhs) < 0

    private fun compareEntries(lhs: ClipboardEntry, rhs: ClipboardEntry): Int {
        if (lhs.isPinned != rhs.isPinned) return if (lhs.isPinned) -1 else 1
        return parseInstant(rhs.copiedAt).compareTo(parseInstant(lhs.copiedAt))
    }

    fun isExpired(entry: ClipboardEntry, retentionDays: Int, now: Instant = Instant.now()): Boolean {
        if (retentionDays <= 0) return false
        if (entry.kind == ClipboardEntryKind.TEXT) return false
        if (entry.isPinned) return false
        val cutoff = now.minus(Duration.ofDays(retentionDays.toLong()))
        return parseInstant(entry.copiedAt).isBefore(cutoff)
    }

    private fun parseInstant(value: String): Instant = runCatching { Instant.parse(value) }.getOrDefault(Instant.EPOCH)
}

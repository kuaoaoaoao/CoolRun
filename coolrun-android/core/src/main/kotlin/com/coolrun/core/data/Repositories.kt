package com.coolrun.core.data

import com.coolrun.core.domain.ClipboardLimits
import com.coolrun.core.domain.ClipboardRetention
import com.coolrun.core.model.Birthday
import com.coolrun.core.model.CalendarArchive
import com.coolrun.core.model.ClipboardArchive
import com.coolrun.core.model.ClipboardEntry
import com.coolrun.core.model.Countdown
import com.coolrun.core.model.EnglishProgressArchive
import com.coolrun.core.model.Note
import com.coolrun.core.model.NoteGroup
import com.coolrun.core.model.NotesArchive
import com.coolrun.core.nowIso8601
import java.io.File
import java.time.Instant
import java.util.UUID

class NotesRepository(private val store: JsonFileStore<NotesArchive>) {
    private val lock = Any()
    private var archive: NotesArchive = store.load() ?: NotesArchive()

    val snapshot: NotesArchive get() = synchronized(lock) { archive }
    val notes: List<Note> get() = synchronized(lock) { archive.notes }
    val groups: List<NoteGroup> get() = synchronized(lock) { archive.groups }

    fun addNote(
        title: String,
        body: String,
        groupID: String? = null,
        now: String = nowIso8601(),
    ): Note = synchronized(lock) {
        val note = Note(
            id = UUID.randomUUID().toString(),
            title = title.trim(),
            body = body,
            groupID = groupID,
            isPinned = false,
            createdAt = now,
            updatedAt = now,
        )
        archive = archive.copy(notes = archive.notes + note)
        persist()
        note
    }

    fun updateNote(note: Note, now: String = nowIso8601()) = synchronized(lock) {
        val updated = note.copy(updatedAt = now)
        archive = archive.copy(notes = archive.notes.map { if (it.id == note.id) updated else it })
        persist()
    }

    fun togglePin(id: String) = synchronized(lock) {
        archive = archive.copy(
            notes = archive.notes.map { if (it.id == id) it.copy(isPinned = !it.isPinned) else it },
        )
        persist()
    }

    fun deleteNote(id: String) = synchronized(lock) {
        archive = archive.copy(notes = archive.notes.filterNot { it.id == id })
        persist()
    }

    fun addGroup(name: String, now: String = nowIso8601()): NoteGroup = synchronized(lock) {
        val group = NoteGroup(
            id = UUID.randomUUID().toString(),
            name = name.trim(),
            createdAt = now,
            updatedAt = now,
        )
        archive = archive.copy(groups = archive.groups + group)
        persist()
        group
    }

    fun deleteGroup(id: String) = synchronized(lock) {
        archive = archive.copy(
            groups = archive.groups.filterNot { it.id == id },
            notes = archive.notes.map { if (it.groupID == id) it.copy(groupID = null) else it },
        )
        persist()
    }

    fun replaceAll(newArchive: NotesArchive) = synchronized(lock) {
        archive = newArchive
        persist()
    }

    private fun persist() = store.save(archive)
}

class ClipboardRepository(
    private val store: JsonFileStore<ClipboardArchive>,
    private val imagesDir: File? = null,
) {
    private val lock = Any()

    @Volatile
    var entryLimit: Int = ClipboardLimits.ENTRY_LIMIT

    @Volatile
    var retentionDays: Int = ClipboardLimits.DEFAULT_MEDIA_RETENTION_DAYS

    private var archive: ClipboardArchive = store.load() ?: ClipboardArchive()

    val snapshot: ClipboardArchive get() = synchronized(lock) { archive }
    val entries: List<ClipboardEntry> get() = synchronized(lock) { archive.entries }

    fun addText(text: String, now: Instant = Instant.now()): ClipboardEntry? {
        if (text.isEmpty()) return null
        val entry = ClipboardEntry(
            id = UUID.randomUUID().toString(),
            text = ClipboardLimits.clampedText(text),
            copiedAt = now.toString(),
        )
        insert(entry)
        return entry
    }

    fun addImage(
        fileName: String,
        width: Int,
        height: Int,
        now: Instant = Instant.now(),
    ): ClipboardEntry {
        val entry = ClipboardEntry(
            id = UUID.randomUUID().toString(),
            text = "Image ${width}×${height}",
            copiedAt = now.toString(),
            imageFileName = fileName,
            imageWidth = width,
            imageHeight = height,
        )
        insert(entry)
        return entry
    }

    fun addFiles(paths: List<String>, now: Instant = Instant.now()): ClipboardEntry? {
        if (paths.isEmpty()) return null
        val names = paths.joinToString(", ") { File(it).name }
        val entry = ClipboardEntry(
            id = UUID.randomUUID().toString(),
            text = names,
            copiedAt = now.toString(),
            filePaths = paths,
        )
        insert(entry)
        return entry
    }

    private fun insert(entry: ClipboardEntry) = synchronized(lock) {
        val previous = archive.entries
        val next = ClipboardRetention.retained(previous + entry, entryLimit)
        archive = archive.copy(entries = next)
        persist()
        deleteOrphanImages(previous, next)
    }

    fun togglePin(id: String) = synchronized(lock) {
        val previous = archive.entries
        val next = ClipboardRetention.retained(
            previous.map { if (it.id == id) it.copy(isPinned = !it.isPinned) else it },
            entryLimit,
        )
        archive = archive.copy(entries = next)
        persist()
        deleteOrphanImages(previous, next)
    }

    fun delete(id: String) = synchronized(lock) {
        val previous = archive.entries
        val next = previous.filterNot { it.id == id }
        archive = archive.copy(entries = next)
        persist()
        deleteOrphanImages(previous, next)
    }

    fun trim() = synchronized(lock) {
        val previous = archive.entries
        val next = ClipboardRetention.retained(previous, entryLimit)
        archive = archive.copy(entries = next)
        persist()
        deleteOrphanImages(previous, next)
    }

    fun pruneExpired(now: Instant = Instant.now()) = synchronized(lock) {
        val previous = archive.entries
        val remaining = previous.filterNot { ClipboardRetention.isExpired(it, retentionDays, now) }
        if (remaining.size == previous.size) return
        archive = archive.copy(entries = remaining)
        persist()
        deleteOrphanImages(previous, remaining)
    }

    fun replaceAll(newArchive: ClipboardArchive) = synchronized(lock) {
        val previous = archive.entries
        val sanitizedEntries = newArchive.entries.map { entry ->
            val img = entry.imageFileName
            if (img != null && !isSafeImageFileName(img)) {
                entry.copy(imageFileName = null, imageWidth = null, imageHeight = null)
            } else {
                entry
            }
        }
        archive = newArchive.copy(entries = sanitizedEntries)
        persist()
        deleteOrphanImages(previous, archive.entries)
    }

    private fun deleteOrphanImages(previous: List<ClipboardEntry>, remaining: List<ClipboardEntry>) {
        val dir = imagesDir ?: return
        val remainingFiles = remaining.mapNotNull { it.imageFileName }.toSet()
        val removedFiles = previous.mapNotNull { it.imageFileName }.toSet() - remainingFiles
        for (fileName in removedFiles) {
            safeImageFile(dir, fileName)?.delete()
        }
    }

    companion object {
        fun isSafeImageFileName(fileName: String): Boolean {
            if (fileName.isBlank()) return false
            if (fileName == "." || fileName == "..") return false
            if (fileName.contains('/') || fileName.contains('\\') || fileName.contains("..")) return false
            return true
        }

        fun safeImageFile(imagesDir: File, fileName: String): File? {
            if (!isSafeImageFileName(fileName)) return null
            val canonicalDir = runCatching { imagesDir.canonicalFile }.getOrNull() ?: return null
            val candidate = runCatching { File(canonicalDir, fileName).canonicalFile }.getOrNull() ?: return null
            return if (candidate.parentFile == canonicalDir) candidate else null
        }
    }

    private fun persist() = store.save(archive)
}

class CalendarRepository(private val store: JsonFileStore<CalendarArchive>) {
    private val lock = Any()
    private var archive: CalendarArchive = store.load() ?: CalendarArchive()

    val snapshot: CalendarArchive get() = synchronized(lock) { archive }
    val birthdays: List<Birthday> get() = synchronized(lock) { archive.birthdays }
    val countdowns: List<Countdown> get() = synchronized(lock) { archive.countdowns }

    fun addBirthday(
        name: String,
        lunarMonth: Int,
        lunarDay: Int,
        isLeapMonth: Boolean = false,
        note: String = "",
    ): Birthday = synchronized(lock) {
        val birthday = Birthday(
            id = UUID.randomUUID().toString(),
            name = name.trim(),
            lunarMonth = lunarMonth.coerceIn(1, 12),
            lunarDay = lunarDay.coerceIn(1, 30),
            isLeapMonth = isLeapMonth,
            note = note,
        )
        archive = archive.copy(birthdays = archive.birthdays + birthday)
        persist()
        birthday
    }

    fun deleteBirthday(id: String) = synchronized(lock) {
        archive = archive.copy(birthdays = archive.birthdays.filterNot { it.id == id })
        persist()
    }

    fun addCountdown(
        name: String,
        month: Int,
        day: Int,
        isLunar: Boolean = false,
        isLeapMonth: Boolean = false,
        repeatsAnnually: Boolean = false,
        targetYear: Int? = null,
        note: String = "",
    ): Countdown = synchronized(lock) {
        val validYear = targetYear?.coerceIn(1900, 2200)
        val countdown = Countdown(
            id = UUID.randomUUID().toString(),
            name = name.trim(),
            isLunar = isLunar,
            month = month.coerceIn(1, 12),
            day = day.coerceIn(1, 31),
            isLeapMonth = isLeapMonth,
            repeatsAnnually = repeatsAnnually,
            targetYear = validYear,
            note = note,
        )
        archive = archive.copy(countdowns = archive.countdowns + countdown)
        persist()
        countdown
    }

    fun deleteCountdown(id: String) = synchronized(lock) {
        archive = archive.copy(countdowns = archive.countdowns.filterNot { it.id == id })
        persist()
    }

    fun replaceAll(newArchive: CalendarArchive) = synchronized(lock) {
        archive = newArchive
        persist()
    }

    private fun persist() = store.save(archive)
}

class EnglishRepository(private val store: JsonFileStore<EnglishProgressArchive>) {
    private val lock = Any()
    private var archive: EnglishProgressArchive = store.load() ?: EnglishProgressArchive()

    val snapshot: EnglishProgressArchive get() = synchronized(lock) { archive }
    val knownCount: Int get() = synchronized(lock) { archive.knownWordIds.size }

    fun isKnown(id: String): Boolean = synchronized(lock) { id in archive.knownWordIds }

    fun isFavorite(id: String): Boolean = synchronized(lock) { id in archive.favoriteWordIds }

    fun setKnown(id: String, known: Boolean, now: String = nowIso8601()) = synchronized(lock) {
        val ids = archive.knownWordIds.toMutableSet()
        if (known) ids.add(id) else ids.remove(id)
        archive = archive.copy(knownWordIds = ids.toList(), updatedAt = now)
        persist()
    }

    fun toggleFavorite(id: String, now: String = nowIso8601()) = synchronized(lock) {
        val ids = archive.favoriteWordIds.toMutableSet()
        if (!ids.add(id)) ids.remove(id)
        archive = archive.copy(favoriteWordIds = ids.toList(), updatedAt = now)
        persist()
    }

    fun replaceAll(newArchive: EnglishProgressArchive) = synchronized(lock) {
        archive = newArchive
        persist()
    }

    private fun persist() = store.save(archive)
}

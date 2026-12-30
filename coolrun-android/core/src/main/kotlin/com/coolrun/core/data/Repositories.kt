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
    private var archive: NotesArchive = store.load() ?: NotesArchive()

    val snapshot: NotesArchive get() = archive
    val notes: List<Note> get() = archive.notes
    val groups: List<NoteGroup> get() = archive.groups

    fun addNote(
        title: String,
        body: String,
        groupID: String? = null,
        now: String = nowIso8601(),
    ): Note {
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
        return note
    }

    fun updateNote(note: Note, now: String = nowIso8601()) {
        val updated = note.copy(updatedAt = now)
        archive = archive.copy(notes = archive.notes.map { if (it.id == note.id) updated else it })
        persist()
    }

    fun togglePin(id: String) {
        archive = archive.copy(
            notes = archive.notes.map { if (it.id == id) it.copy(isPinned = !it.isPinned) else it },
        )
        persist()
    }

    fun deleteNote(id: String) {
        archive = archive.copy(notes = archive.notes.filterNot { it.id == id })
        persist()
    }

    fun addGroup(name: String, now: String = nowIso8601()): NoteGroup {
        val group = NoteGroup(
            id = UUID.randomUUID().toString(),
            name = name.trim(),
            createdAt = now,
            updatedAt = now,
        )
        archive = archive.copy(groups = archive.groups + group)
        persist()
        return group
    }

    fun deleteGroup(id: String) {
        archive = archive.copy(
            groups = archive.groups.filterNot { it.id == id },
            notes = archive.notes.map { if (it.groupID == id) it.copy(groupID = null) else it },
        )
        persist()
    }

    fun replaceAll(newArchive: NotesArchive) {
        archive = newArchive
        persist()
    }

    private fun persist() = store.save(archive)
}

class ClipboardRepository(
    private val store: JsonFileStore<ClipboardArchive>,
    private val imagesDir: File? = null,
) {
    var entryLimit: Int = ClipboardLimits.ENTRY_LIMIT
    var retentionDays: Int = ClipboardLimits.DEFAULT_MEDIA_RETENTION_DAYS

    private var archive: ClipboardArchive = store.load() ?: ClipboardArchive()

    val snapshot: ClipboardArchive get() = archive
    val entries: List<ClipboardEntry> get() = archive.entries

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

    private fun insert(entry: ClipboardEntry) {
        archive = archive.copy(entries = ClipboardRetention.retained(archive.entries + entry, entryLimit))
        persist()
    }

    fun togglePin(id: String) {
        archive = archive.copy(
            entries = ClipboardRetention.retained(
                archive.entries.map { if (it.id == id) it.copy(isPinned = !it.isPinned) else it },
                entryLimit,
            ),
        )
        persist()
    }

    fun delete(id: String) {
        val target = archive.entries.firstOrNull { it.id == id }
        if (target?.imageFileName != null) {
            imagesDir?.let { File(it, target.imageFileName).delete() }
        }
        archive = archive.copy(entries = archive.entries.filterNot { it.id == id })
        persist()
    }

    fun trim() {
        archive = archive.copy(entries = ClipboardRetention.retained(archive.entries, entryLimit))
        persist()
    }

    fun pruneExpired(now: Instant = Instant.now()) {
        val remaining = archive.entries.filterNot { ClipboardRetention.isExpired(it, retentionDays, now) }
        if (remaining.size == archive.entries.size) return
        val removed = archive.entries.filter { entry -> remaining.none { it.id == entry.id } }
        for (entry in removed) {
            if (entry.imageFileName != null) imagesDir?.let { File(it, entry.imageFileName).delete() }
        }
        archive = archive.copy(entries = remaining)
        persist()
    }

    fun replaceAll(newArchive: ClipboardArchive) {
        archive = newArchive
        persist()
    }

    private fun persist() = store.save(archive)
}

class CalendarRepository(private val store: JsonFileStore<CalendarArchive>) {
    private var archive: CalendarArchive = store.load() ?: CalendarArchive()

    val snapshot: CalendarArchive get() = archive
    val birthdays: List<Birthday> get() = archive.birthdays
    val countdowns: List<Countdown> get() = archive.countdowns

    fun addBirthday(
        name: String,
        lunarMonth: Int,
        lunarDay: Int,
        isLeapMonth: Boolean = false,
        note: String = "",
    ): Birthday {
        val birthday = Birthday(
            id = UUID.randomUUID().toString(),
            name = name.trim(),
            lunarMonth = lunarMonth,
            lunarDay = lunarDay,
            isLeapMonth = isLeapMonth,
            note = note,
        )
        archive = archive.copy(birthdays = archive.birthdays + birthday)
        persist()
        return birthday
    }

    fun deleteBirthday(id: String) {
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
    ): Countdown {
        val countdown = Countdown(
            id = UUID.randomUUID().toString(),
            name = name.trim(),
            isLunar = isLunar,
            month = month,
            day = day,
            isLeapMonth = isLeapMonth,
            repeatsAnnually = repeatsAnnually,
            targetYear = targetYear,
            note = note,
        )
        archive = archive.copy(countdowns = archive.countdowns + countdown)
        persist()
        return countdown
    }

    fun deleteCountdown(id: String) {
        archive = archive.copy(countdowns = archive.countdowns.filterNot { it.id == id })
        persist()
    }

    fun replaceAll(newArchive: CalendarArchive) {
        archive = newArchive
        persist()
    }

    private fun persist() = store.save(archive)
}

class EnglishRepository(private val store: JsonFileStore<EnglishProgressArchive>) {
    private var archive: EnglishProgressArchive = store.load() ?: EnglishProgressArchive()

    val snapshot: EnglishProgressArchive get() = archive
    val knownCount: Int get() = archive.knownWordIds.size

    fun isKnown(id: String): Boolean = id in archive.knownWordIds

    fun isFavorite(id: String): Boolean = id in archive.favoriteWordIds

    fun setKnown(id: String, known: Boolean, now: String = nowIso8601()) {
        val ids = archive.knownWordIds.toMutableSet()
        if (known) ids.add(id) else ids.remove(id)
        archive = archive.copy(knownWordIds = ids.toList(), updatedAt = now)
        persist()
    }

    fun toggleFavorite(id: String, now: String = nowIso8601()) {
        val ids = archive.favoriteWordIds.toMutableSet()
        if (!ids.add(id)) ids.remove(id)
        archive = archive.copy(favoriteWordIds = ids.toList(), updatedAt = now)
        persist()
    }

    fun replaceAll(newArchive: EnglishProgressArchive) {
        archive = newArchive
        persist()
    }

    private fun persist() = store.save(archive)
}

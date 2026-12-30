package com.coolrun.core.model

import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonObject

@Serializable
data class NotesArchive(
    val version: Int = 1,
    val groups: List<NoteGroup> = emptyList(),
    val notes: List<Note> = emptyList(),
)

@Serializable
data class NoteGroup(
    val id: String,
    val name: String,
    val createdAt: String,
    val updatedAt: String,
)

@Serializable
data class Note(
    val id: String,
    val title: String,
    val body: String,
    val groupID: String? = null,
    val isPinned: Boolean = false,
    val createdAt: String,
    val updatedAt: String,
)

@Serializable
data class ClipboardArchive(
    val version: Int = 1,
    val entries: List<ClipboardEntry> = emptyList(),
)

enum class ClipboardEntryKind {
    TEXT, IMAGE, FILES
}

@Serializable
data class ClipboardEntry(
    val id: String,
    val text: String,
    val copiedAt: String,
    val isPinned: Boolean = false,
    val imageFileName: String? = null,
    val imageWidth: Int? = null,
    val imageHeight: Int? = null,
    val filePaths: List<String>? = null,
) {
    val kind: ClipboardEntryKind
        get() = when {
            !filePaths.isNullOrEmpty() -> ClipboardEntryKind.FILES
            imageFileName != null -> ClipboardEntryKind.IMAGE
            else -> ClipboardEntryKind.TEXT
        }

    val dedupeKey: String
        get() = when (kind) {
            ClipboardEntryKind.FILES -> "files:" + (filePaths ?: emptyList()).sorted().joinToString("\n")
            ClipboardEntryKind.IMAGE -> "image:" + (imageFileName ?: "")
            ClipboardEntryKind.TEXT -> "text:$text"
        }
}

@Serializable
data class CalendarArchive(
    val birthdays: List<Birthday> = emptyList(),
    val countdowns: List<Countdown> = emptyList(),
)

@Serializable
data class Birthday(
    val id: String,
    val name: String,
    val lunarMonth: Int,
    val lunarDay: Int,
    val isLeapMonth: Boolean = false,
    val note: String = "",
)

@Serializable
data class Countdown(
    val id: String,
    val name: String,
    val isLunar: Boolean = false,
    val month: Int,
    val day: Int,
    val isLeapMonth: Boolean = false,
    val repeatsAnnually: Boolean = false,
    val targetYear: Int? = null,
    val note: String = "",
)

@Serializable
data class PortableBackup(
    val schemaVersion: Int = 1,
    val exportedAt: String,
    val appVersion: String,
    val sourcePlatform: String = "android",
    val notes: NotesArchive,
    val clipboard: ClipboardArchive,
    val calendar: CalendarArchive,
    val gold: JsonObject? = null,
    val english: JsonObject? = null,
    val settings: JsonObject? = null,
)

@Serializable
data class EnglishProgressArchive(
    val version: Int = 1,
    val knownWordIds: List<String> = emptyList(),
    val favoriteWordIds: List<String> = emptyList(),
    val updatedAt: String = "",
)

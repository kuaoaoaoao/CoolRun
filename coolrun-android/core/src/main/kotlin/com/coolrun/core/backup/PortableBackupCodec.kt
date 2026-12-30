package com.coolrun.core.backup

import com.coolrun.core.CoolRunJson
import com.coolrun.core.model.CalendarArchive
import com.coolrun.core.model.ClipboardArchive
import com.coolrun.core.model.NotesArchive
import com.coolrun.core.model.PortableBackup
import com.coolrun.core.nowIso8601
import kotlinx.serialization.json.JsonObject

object PortableBackupCodec {
    const val CURRENT_SCHEMA_VERSION = 1
    const val SOURCE_PLATFORM = "android"

    fun create(
        appVersion: String,
        notes: NotesArchive,
        clipboard: ClipboardArchive,
        calendar: CalendarArchive,
        sourcePlatform: String = SOURCE_PLATFORM,
        exportedAt: String = nowIso8601(),
        gold: JsonObject? = null,
        english: JsonObject? = null,
        settings: JsonObject? = null,
    ): PortableBackup = PortableBackup(
        schemaVersion = CURRENT_SCHEMA_VERSION,
        exportedAt = exportedAt,
        appVersion = appVersion,
        sourcePlatform = sourcePlatform,
        notes = notes,
        clipboard = clipboard,
        calendar = calendar,
        gold = gold,
        english = english,
        settings = settings,
    )

    fun encode(backup: PortableBackup): String =
        CoolRunJson.encodeToString(PortableBackup.serializer(), backup)

    fun decode(json: String): PortableBackup {
        val backup = CoolRunJson.decodeFromString(PortableBackup.serializer(), json)
        require(backup.schemaVersion == CURRENT_SCHEMA_VERSION) {
            "Unsupported backup schemaVersion: ${backup.schemaVersion}"
        }
        return backup
    }
}

package com.coolrun.android

import android.content.Context
import android.net.Uri
import androidx.annotation.StringRes
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.ContentPaste
import androidx.compose.material.icons.filled.DateRange
import androidx.compose.material.icons.filled.Edit
import androidx.compose.material.icons.filled.Home
import androidx.compose.material.icons.automirrored.filled.List
import androidx.compose.material.icons.filled.Settings
import androidx.compose.material.icons.filled.SmartToy
import androidx.compose.material.icons.filled.Star
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.graphics.vector.ImageVector
import com.coolrun.core.CoolRunJson
import com.coolrun.core.backup.PortableBackupCodec
import com.coolrun.core.data.CalendarRepository
import com.coolrun.core.data.ClipboardRepository
import com.coolrun.core.data.EnglishRepository
import com.coolrun.core.data.NotesRepository
import com.coolrun.core.data.jsonFileStore
import com.coolrun.core.model.Birthday
import com.coolrun.core.model.Countdown
import com.coolrun.core.model.EnglishProgressArchive
import com.coolrun.core.model.Note
import com.coolrun.core.network.GoldPriceClient
import com.coolrun.core.network.GoldPriceQuote
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import kotlinx.serialization.json.jsonObject
import java.io.File
import java.time.Instant

enum class AppTab(
    @StringRes val labelRes: Int,
    val icon: ImageVector,
) {
    TODAY(R.string.tab_today, Icons.Filled.Home),
    GOLD(R.string.tab_gold, Icons.Filled.Star),
    CALENDAR(R.string.tab_calendar, Icons.Filled.DateRange),
    ENGLISH(R.string.tab_english, Icons.AutoMirrored.Filled.List),
    NOTES(R.string.tab_notes, Icons.Filled.Edit),
    CLIPBOARD(R.string.tab_clipboard, Icons.Filled.ContentPaste),
    AI(R.string.tab_ai, Icons.Filled.SmartToy),
    SETTINGS(R.string.tab_settings, Icons.Filled.Settings),
}

class CoolRunAppState(private val context: Context) {
    private val rootDir = File(context.filesDir, "CoolRun").apply { mkdirs() }
    private val imagesDir = File(rootDir, "clipboard_images").apply { mkdirs() }

    val settings = SettingsStore(context)
    val notesRepo = NotesRepository(jsonFileStore(File(rootDir, "notes.json")))
    val clipboardRepo = ClipboardRepository(
        jsonFileStore(File(rootDir, "clipboard_history.json")),
        imagesDir,
    )
    val calendarRepo = CalendarRepository(jsonFileStore(File(rootDir, "calendar.json")))
    val englishRepo = EnglishRepository(jsonFileStore(File(rootDir, "english_progress.json")))

    val appVersion: String = runCatching {
        context.packageManager.getPackageInfo(context.packageName, 0).versionName
    }.getOrNull() ?: APP_VERSION

    var selectedTab by mutableStateOf(AppTab.TODAY)

    var notes by mutableStateOf(notesRepo.notes)
        private set
    var clipboardEntries by mutableStateOf(clipboardRepo.entries)
        private set
    var birthdays by mutableStateOf(calendarRepo.birthdays)
        private set
    var countdowns by mutableStateOf(calendarRepo.countdowns)
        private set
    var englishKnownIds by mutableStateOf(englishRepo.snapshot.knownWordIds.toSet())
        private set
    var englishFavoriteIds by mutableStateOf(englishRepo.snapshot.favoriteWordIds.toSet())
        private set

    var clipboardLimit by mutableStateOf(settings.clipboardLimit)
        private set
    var clipboardRetentionDays by mutableStateOf(settings.clipboardRetentionDays)
        private set
    var aiBaseUrl by mutableStateOf(settings.aiBaseUrl)
        private set
    var aiModel by mutableStateOf(settings.aiModel)
        private set
    var aiApiKey by mutableStateOf(settings.aiApiKey)
        private set

    var goldQuote by mutableStateOf<GoldPriceQuote?>(null)
        private set
    var goldLoading by mutableStateOf(false)
        private set
    var goldError by mutableStateOf<String?>(null)
        private set

    var aiMessages by mutableStateOf<List<AiChatMessage>>(emptyList())
        private set
    var aiLoading by mutableStateOf(false)
        private set
    var aiError by mutableStateOf<String?>(null)
        private set

    init {
        clipboardRepo.entryLimit = settings.clipboardLimit
        clipboardRepo.retentionDays = settings.clipboardRetentionDays
        clipboardRepo.pruneExpired()
        refreshAll()
    }

    private fun refreshAll() {
        notes = notesRepo.notes
        clipboardEntries = clipboardRepo.entries
        birthdays = calendarRepo.birthdays
        countdowns = calendarRepo.countdowns
        englishKnownIds = englishRepo.snapshot.knownWordIds.toSet()
        englishFavoriteIds = englishRepo.snapshot.favoriteWordIds.toSet()
    }

    fun pruneClipboard() {
        clipboardRepo.retentionDays = clipboardRetentionDays
        clipboardRepo.pruneExpired()
        clipboardEntries = clipboardRepo.entries
    }

    fun captureText(text: String) {
        if (text.isEmpty()) return
        clipboardRepo.addText(text)
        clipboardEntries = clipboardRepo.entries
    }

    fun captureSharedText(text: String) {
        captureText(text)
        selectedTab = AppTab.CLIPBOARD
    }

    fun captureSharedImage(uri: Uri) {
        val image = ClipboardPlatform.saveSharedImage(context, uri, imagesDir) ?: return
        clipboardRepo.addImage(image.fileName, image.width, image.height)
        clipboardEntries = clipboardRepo.entries
        selectedTab = AppTab.CLIPBOARD
    }

    fun readClipboard(): Boolean {
        val text = ClipboardPlatform.readText(context) ?: return false
        captureText(text)
        return true
    }

    fun toggleClipboardPin(id: String) {
        clipboardRepo.togglePin(id)
        clipboardEntries = clipboardRepo.entries
    }

    fun deleteClipboardEntry(id: String) {
        clipboardRepo.delete(id)
        clipboardEntries = clipboardRepo.entries
    }

    fun updateClipboardLimit(value: Int) {
        val safe = com.coolrun.core.domain.ClipboardLimits.sanitizedLimit(value)
        settings.clipboardLimit = safe
        clipboardLimit = safe
        clipboardRepo.entryLimit = safe
        clipboardRepo.trim()
        clipboardEntries = clipboardRepo.entries
    }

    fun updateClipboardRetentionDays(value: Int) {
        val safe = com.coolrun.core.domain.ClipboardLimits.sanitizedRetentionDays(value)
        settings.clipboardRetentionDays = safe
        clipboardRetentionDays = safe
        clipboardRepo.retentionDays = safe
        clipboardRepo.pruneExpired()
        clipboardEntries = clipboardRepo.entries
    }

    fun addNote(title: String, body: String) {
        if (title.isBlank() && body.isBlank()) return
        notesRepo.addNote(title = title.ifBlank { body.lineSequence().firstOrNull().orEmpty().take(40) }, body = body)
        notes = notesRepo.notes
    }

    fun toggleNotePin(id: String) {
        notesRepo.togglePin(id)
        notes = notesRepo.notes
    }

    fun deleteNote(id: String) {
        notesRepo.deleteNote(id)
        notes = notesRepo.notes
    }

    fun addCountdown(name: String, month: Int, day: Int, targetYear: Int?) {
        if (name.isBlank()) return
        calendarRepo.addCountdown(
            name = name,
            month = month.coerceIn(1, 12),
            day = day.coerceIn(1, 31),
            repeatsAnnually = targetYear == null,
            targetYear = targetYear,
        )
        countdowns = calendarRepo.countdowns
    }

    fun deleteCountdown(id: String) {
        calendarRepo.deleteCountdown(id)
        countdowns = calendarRepo.countdowns
    }

    fun addBirthday(name: String, lunarMonth: Int, lunarDay: Int) {
        if (name.isBlank()) return
        calendarRepo.addBirthday(name, lunarMonth.coerceIn(1, 12), lunarDay.coerceIn(1, 30))
        birthdays = calendarRepo.birthdays
    }

    fun deleteBirthday(id: String) {
        calendarRepo.deleteBirthday(id)
        birthdays = calendarRepo.birthdays
    }

    fun toggleEnglishKnown(id: String) {
        englishRepo.setKnown(id, id !in englishKnownIds)
        englishKnownIds = englishRepo.snapshot.knownWordIds.toSet()
    }

    fun toggleEnglishFavorite(id: String) {
        englishRepo.toggleFavorite(id)
        englishFavoriteIds = englishRepo.snapshot.favoriteWordIds.toSet()
    }

    fun refreshGold(scope: CoroutineScope) {
        if (goldLoading) return
        goldLoading = true
        goldError = null
        scope.launch {
            val result = withContext(Dispatchers.IO) {
                runCatching { GoldPriceClient().fetchCnyPerGram() }
            }
            result.onSuccess {
                goldQuote = it
                goldError = null
            }.onFailure {
                goldError = it.message ?: "Gold price request failed"
            }
            goldLoading = false
        }
    }

    fun updateAiConfig(baseUrl: String, model: String, apiKey: String) {
        settings.aiBaseUrl = baseUrl
        settings.aiModel = model
        settings.aiApiKey = apiKey
        aiBaseUrl = settings.aiBaseUrl
        aiModel = settings.aiModel
        aiApiKey = settings.aiApiKey
    }

    fun sendAiMessage(text: String, scope: CoroutineScope) {
        val trimmed = text.trim()
        if (trimmed.isEmpty() || aiLoading) return
        val history = aiMessages + AiChatMessage("user", trimmed)
        aiMessages = history
        aiLoading = true
        aiError = null
        val baseUrl = aiBaseUrl
        val model = aiModel
        val apiKey = aiApiKey
        scope.launch {
            val result = withContext(Dispatchers.IO) {
                runCatching { AiService().complete(baseUrl, model, apiKey, history) }
            }
            result.onSuccess {
                aiMessages = aiMessages + AiChatMessage("assistant", it)
            }.onFailure {
                aiError = it.message ?: "AI request failed"
            }
            aiLoading = false
        }
    }

    fun clearAi() {
        aiMessages = emptyList()
        aiError = null
    }

    fun exportBackup(): String {
        val englishJson = CoolRunJson.encodeToJsonElement(
            EnglishProgressArchive.serializer(),
            englishRepo.snapshot,
        ).jsonObject
        val backup = PortableBackupCodec.create(
            appVersion = appVersion,
            notes = notesRepo.snapshot,
            clipboard = clipboardRepo.snapshot,
            calendar = calendarRepo.snapshot,
            exportedAt = Instant.now().toString(),
            english = englishJson,
        )
        return PortableBackupCodec.encode(backup)
    }

    fun importBackup(json: String): Result<Unit> = runCatching {
        val backup = PortableBackupCodec.decode(json)
        notesRepo.replaceAll(backup.notes)
        clipboardRepo.replaceAll(backup.clipboard)
        calendarRepo.replaceAll(backup.calendar)
        backup.english?.let { element ->
            // 其他端的 english 字段结构可能不同，解析失败时保留本地进度，不影响笔记/剪切板/日历导入。
            runCatching {
                CoolRunJson.decodeFromJsonElement(EnglishProgressArchive.serializer(), element)
            }.onSuccess { englishRepo.replaceAll(it) }
        }
        refreshAll()
    }

    companion object {
        const val APP_VERSION = "4.3.0"
    }
}

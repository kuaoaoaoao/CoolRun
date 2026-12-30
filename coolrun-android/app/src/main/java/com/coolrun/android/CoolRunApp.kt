package com.coolrun.android

import android.graphics.Bitmap
import android.widget.Toast
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.Image
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.Send
import androidx.compose.material.icons.filled.Delete
import androidx.compose.material.icons.filled.Refresh
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.FilterChip
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Scaffold
import androidx.compose.material3.ScrollableTabRow
import androidx.compose.material3.Surface
import androidx.compose.material3.Tab
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.TopAppBar
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.produceState
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import com.coolrun.core.data.ClipboardRepository
import com.coolrun.core.domain.ClipboardLimits
import com.coolrun.core.domain.EnglishSampleCatalog
import com.coolrun.core.model.ClipboardEntry
import com.coolrun.core.model.ClipboardEntryKind
import com.coolrun.core.model.Countdown
import com.coolrun.core.model.Note
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.io.File
import java.time.LocalDate
import java.time.YearMonth
import java.time.temporal.ChronoUnit
import java.util.Locale

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun CoolRunApp(state: CoolRunAppState) {
    Scaffold(
        topBar = {
            Column {
                TopAppBar(
                    title = { Text(stringResource(state.selectedTab.labelRes)) },
                )
                ScrollableTabRow(
                    selectedTabIndex = state.selectedTab.ordinal,
                    edgePadding = 0.dp,
                ) {
                    AppTab.entries.forEach { tab ->
                        Tab(
                            selected = state.selectedTab == tab,
                            onClick = { state.selectedTab = tab },
                            text = { Text(stringResource(tab.labelRes)) },
                            icon = { Icon(tab.icon, contentDescription = null) },
                        )
                    }
                }
            }
        },
    ) { padding ->
        Box(
            Modifier
                .padding(padding)
                .fillMaxSize(),
        ) {
            when (state.selectedTab) {
                AppTab.TODAY -> TodayScreen(state)
                AppTab.GOLD -> GoldScreen(state)
                AppTab.CALENDAR -> CalendarScreen(state)
                AppTab.ENGLISH -> EnglishScreen(state)
                AppTab.NOTES -> NotesScreen(state)
                AppTab.CLIPBOARD -> ClipboardScreen(state)
                AppTab.AI -> AiScreen(state)
                AppTab.SETTINGS -> SettingsScreen(state)
            }
        }
    }
}

@Composable
private fun SummaryCard(
    title: String,
    modifier: Modifier = Modifier,
    content: @Composable () -> Unit,
) {
    Card(
        modifier = modifier.fillMaxWidth(),
        colors = CardDefaults.cardColors(
            containerColor = MaterialTheme.colorScheme.surfaceVariant.copy(alpha = 0.55f),
        ),
    ) {
        Column(Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
            Text(
                text = title,
                style = MaterialTheme.typography.titleMedium,
                fontWeight = FontWeight.SemiBold,
            )
            content()
        }
    }
}

@Composable
private fun ScreenColumn(content: @Composable () -> Unit) {
    Column(
        modifier = Modifier
            .fillMaxSize()
            .verticalScroll(rememberScrollState())
            .padding(16.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        content()
    }
}

private fun daysLeft(countdown: Countdown, today: LocalDate = LocalDate.now()): Long? {
    if (countdown.isLunar) return null
    return runCatching {
        val targetYear = countdown.targetYear
        val date = if (targetYear != null && !countdown.repeatsAnnually) {
            LocalDate.of(
                targetYear,
                countdown.month,
                countdown.day.coerceAtMost(YearMonth.of(targetYear, countdown.month).lengthOfMonth()),
            )
        } else {
            var year = today.year
            var candidate = LocalDate.of(
                year,
                countdown.month,
                countdown.day.coerceAtMost(YearMonth.of(year, countdown.month).lengthOfMonth()),
            )
            if (candidate.isBefore(today)) {
                year += 1
                candidate = LocalDate.of(
                    year,
                    countdown.month,
                    countdown.day.coerceAtMost(YearMonth.of(year, countdown.month).lengthOfMonth()),
                )
            }
            candidate
        }
        ChronoUnit.DAYS.between(today, date)
    }.getOrNull()
}

@Composable
private fun TodayScreen(state: CoolRunAppState) {
    LaunchedEffect(Unit) {
        state.refreshGold(auto = true)
    }
    ScreenColumn {
        SummaryCard(title = stringResource(R.string.today_gold)) {
            val quote = state.goldQuote
            when {
                state.goldLoading && quote == null -> Text(stringResource(R.string.gold_loading))
                quote != null -> {
                    Text(
                        text = String.format(Locale.US, "%.2f", quote.cnyPerGram),
                        style = MaterialTheme.typography.headlineSmall,
                        fontWeight = FontWeight.Bold,
                    )
                    Text(stringResource(R.string.gold_per_gram))
                }
                state.goldError != null -> Text(
                    text = stringResource(R.string.gold_error),
                    color = MaterialTheme.colorScheme.error,
                )
                else -> Text(stringResource(R.string.gold_no_data))
            }
            OutlinedButton(onClick = { state.refreshGold() }) {
                Icon(Icons.Filled.Refresh, contentDescription = null)
                Spacer(Modifier.width(6.dp))
                Text(stringResource(R.string.today_refresh))
            }
        }

        val next = state.countdowns
            .mapNotNull { countdown -> daysLeft(countdown)?.takeIf { it >= 0 }?.let { countdown to it } }
            .minByOrNull { it.second }
        SummaryCard(title = stringResource(R.string.today_next_countdown)) {
            if (next == null) {
                Text(stringResource(R.string.today_no_countdown))
            } else {
                Text(next.first.name, style = MaterialTheme.typography.titleMedium)
                Text(stringResource(R.string.calendar_days_left, next.second.toInt()))
            }
        }

        SummaryCard(title = stringResource(R.string.today_english)) {
            Text(
                stringResource(
                    R.string.english_progress,
                ) + ": " + state.englishKnownIds.size + " / " + EnglishSampleCatalog.items.size +
                    " " + stringResource(R.string.today_words),
            )
        }

        Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            SummaryCard(
                title = stringResource(R.string.today_notes),
                modifier = Modifier.weight(1f),
            ) {
                Text("${state.notes.size} ${stringResource(R.string.today_count)}")
            }
            SummaryCard(
                title = stringResource(R.string.today_clipboard),
                modifier = Modifier.weight(1f),
            ) {
                Text("${state.clipboardEntries.size} ${stringResource(R.string.today_count)}")
            }
        }
    }
}

@Composable
private fun GoldScreen(state: CoolRunAppState) {
    LaunchedEffect(Unit) {
        state.refreshGold(auto = true)
    }
    ScreenColumn {
        SummaryCard(title = stringResource(R.string.gold_price)) {
            val quote = state.goldQuote
            when {
                state.goldLoading && quote == null -> Text(stringResource(R.string.gold_loading))
                quote != null -> {
                    Text(
                        text = String.format(Locale.US, "%.2f", quote.cnyPerGram),
                        style = MaterialTheme.typography.displaySmall,
                        fontWeight = FontWeight.Bold,
                    )
                    Text(stringResource(R.string.gold_per_gram))
                    val change = quote.changeAmount
                    val rate = quote.changeRatePercent
                    if (change != null) {
                        val sign = if (change >= 0) "+" else ""
                        val rateText = rate?.let { String.format(Locale.US, " (%+.2f%%)", it) } ?: ""
                        Text(
                            text = stringResource(R.string.gold_change) + ": " + sign +
                                String.format(Locale.US, "%.2f", change) + rateText,
                            color = if (change >= 0) MaterialTheme.colorScheme.primary else MaterialTheme.colorScheme.error,
                        )
                    }
                    if (quote.isMarketClosed) {
                        Text(stringResource(R.string.gold_market_closed))
                    }
                    Text(
                        text = stringResource(R.string.gold_updated) + ": " + quote.updatedAt,
                        style = MaterialTheme.typography.bodySmall,
                    )
                    Text(
                        text = stringResource(R.string.gold_source) + ": " + quote.source,
                        style = MaterialTheme.typography.bodySmall,
                    )
                }
                state.goldError != null -> Text(
                    text = stringResource(R.string.gold_error) + "\n" + (state.goldError ?: ""),
                    color = MaterialTheme.colorScheme.error,
                )
                else -> Text(stringResource(R.string.gold_no_data))
            }
            Button(onClick = { state.refreshGold() }, enabled = !state.goldLoading) {
                Icon(Icons.Filled.Refresh, contentDescription = null)
                Spacer(Modifier.width(6.dp))
                Text(stringResource(if (quote == null) R.string.gold_fetch else R.string.gold_refresh))
            }
        }
    }
}

@Composable
private fun CalendarScreen(state: CoolRunAppState) {
    var showCountdownDialog by remember { mutableStateOf(false) }
    var showBirthdayDialog by remember { mutableStateOf(false) }

    LazyColumn(
        modifier = Modifier.fillMaxSize(),
        contentPadding = PaddingValues(16.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        item(key = "calendar_actions") {
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.spacedBy(8.dp),
            ) {
                Button(
                    onClick = { showCountdownDialog = true },
                    modifier = Modifier.weight(1f),
                ) { Text(stringResource(R.string.calendar_add_countdown)) }
                OutlinedButton(
                    onClick = { showBirthdayDialog = true },
                    modifier = Modifier.weight(1f),
                ) { Text(stringResource(R.string.calendar_add_birthday)) }
            }
        }

        item(key = "calendar_countdowns_header") {
            Text(
                text = stringResource(R.string.calendar_countdowns),
                style = MaterialTheme.typography.titleMedium,
                fontWeight = FontWeight.SemiBold,
            )
        }
        if (state.countdowns.isEmpty()) {
            item(key = "calendar_countdowns_empty") {
                Text(stringResource(R.string.calendar_no_items), color = MaterialTheme.colorScheme.onSurfaceVariant)
            }
        }
        items(state.countdowns, key = { "cd_${it.id}" }) { countdown ->
            Card(Modifier.fillMaxWidth()) {
                Row(
                    modifier = Modifier.padding(12.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Column(Modifier.weight(1f)) {
                        Text(countdown.name, fontWeight = FontWeight.SemiBold)
                        val days = daysLeft(countdown)
                        val detail = when {
                            days == null -> "${countdown.month}/${countdown.day}"
                            days > 0 -> stringResource(R.string.calendar_days_left, days.toInt())
                            days == 0L -> stringResource(R.string.calendar_today)
                            else -> stringResource(R.string.calendar_passed)
                        }
                        Text(detail, style = MaterialTheme.typography.bodySmall)
                        if (countdown.note.isNotBlank()) {
                            Text(countdown.note, style = MaterialTheme.typography.bodySmall)
                        }
                    }
                    IconButton(onClick = { state.deleteCountdown(countdown.id) }) {
                        Icon(Icons.Filled.Delete, contentDescription = stringResource(R.string.calendar_delete))
                    }
                }
            }
        }

        item(key = "calendar_divider") {
            HorizontalDivider()
        }

        item(key = "calendar_birthdays_header") {
            Text(
                text = stringResource(R.string.calendar_birthdays),
                style = MaterialTheme.typography.titleMedium,
                fontWeight = FontWeight.SemiBold,
            )
        }
        if (state.birthdays.isEmpty()) {
            item(key = "calendar_birthdays_empty") {
                Text(stringResource(R.string.calendar_no_items), color = MaterialTheme.colorScheme.onSurfaceVariant)
            }
        }
        items(state.birthdays, key = { "bd_${it.id}" }) { birthday ->
            Card(Modifier.fillMaxWidth()) {
                Row(
                    modifier = Modifier.padding(12.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Column(Modifier.weight(1f)) {
                        Text(birthday.name, fontWeight = FontWeight.SemiBold)
                        Text(
                            text = stringResource(R.string.calendar_lunar_month) + " " +
                                birthday.lunarMonth + " · " +
                                stringResource(R.string.calendar_lunar_day) + " " + birthday.lunarDay,
                            style = MaterialTheme.typography.bodySmall,
                        )
                        if (birthday.note.isNotBlank()) {
                            Text(birthday.note, style = MaterialTheme.typography.bodySmall)
                        }
                    }
                    IconButton(onClick = { state.deleteBirthday(birthday.id) }) {
                        Icon(Icons.Filled.Delete, contentDescription = stringResource(R.string.calendar_delete))
                    }
                }
            }
        }
    }

    if (showCountdownDialog) {
        CountdownDialog(
            onDismiss = { showCountdownDialog = false },
            onSave = { name, month, day, year ->
                state.addCountdown(name, month, day, year)
                showCountdownDialog = false
            },
        )
    }
    if (showBirthdayDialog) {
        BirthdayDialog(
            onDismiss = { showBirthdayDialog = false },
            onSave = { name, month, day ->
                state.addBirthday(name, month, day)
                showBirthdayDialog = false
            },
        )
    }
}

@Composable
private fun CountdownDialog(
    onDismiss: () -> Unit,
    onSave: (String, Int, Int, Int?) -> Unit,
) {
    var name by remember { mutableStateOf("") }
    var month by remember { mutableStateOf("") }
    var day by remember { mutableStateOf("") }
    var year by remember { mutableStateOf("") }

    val parsedMonth = month.toIntOrNull()
    val parsedDay = day.toIntOrNull()
    val parsedYear = year.toIntOrNull()
    val yearValid = year.isBlank() || (parsedYear != null && parsedYear in 1900..2200)
    val maxDayForMonth = if (parsedMonth != null && parsedMonth in 1..12) {
        runCatching {
            YearMonth.of(parsedYear?.takeIf { it in 1900..2200 } ?: 2024, parsedMonth).lengthOfMonth()
        }.getOrDefault(31)
    } else {
        31
    }
    val canSave = name.isNotBlank() &&
        parsedMonth != null && parsedMonth in 1..12 &&
        parsedDay != null && parsedDay in 1..maxDayForMonth &&
        yearValid

    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text(stringResource(R.string.calendar_add_countdown)) },
        text = {
            Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                OutlinedTextField(
                    value = name,
                    onValueChange = { name = it },
                    label = { Text(stringResource(R.string.calendar_name)) },
                    singleLine = true,
                )
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    OutlinedTextField(
                        value = month,
                        onValueChange = { month = it.filter(Char::isDigit).take(2) },
                        label = { Text(stringResource(R.string.calendar_month)) },
                        singleLine = true,
                        isError = month.isNotEmpty() && (parsedMonth == null || parsedMonth !in 1..12),
                        keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number),
                        modifier = Modifier.weight(1f),
                    )
                    OutlinedTextField(
                        value = day,
                        onValueChange = { day = it.filter(Char::isDigit).take(2) },
                        label = { Text(stringResource(R.string.calendar_day)) },
                        singleLine = true,
                        isError = day.isNotEmpty() && (parsedDay == null || parsedDay !in 1..maxDayForMonth),
                        keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number),
                        modifier = Modifier.weight(1f),
                    )
                }
                OutlinedTextField(
                    value = year,
                    onValueChange = { year = it.filter(Char::isDigit).take(4) },
                    label = { Text(stringResource(R.string.calendar_year_optional)) },
                    singleLine = true,
                    isError = !yearValid,
                    keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number),
                )
            }
        },
        confirmButton = {
            TextButton(
                enabled = canSave,
                onClick = {
                    if (canSave && parsedMonth != null && parsedDay != null) {
                        onSave(name, parsedMonth, parsedDay, parsedYear)
                    }
                },
            ) { Text(stringResource(R.string.notes_save)) }
        },
        dismissButton = {
            TextButton(onClick = onDismiss) { Text(stringResource(R.string.notes_cancel)) }
        },
    )
}

@Composable
private fun BirthdayDialog(
    onDismiss: () -> Unit,
    onSave: (String, Int, Int) -> Unit,
) {
    var name by remember { mutableStateOf("") }
    var month by remember { mutableStateOf("") }
    var day by remember { mutableStateOf("") }

    val parsedMonth = month.toIntOrNull()
    val parsedDay = day.toIntOrNull()
    val canSave = name.isNotBlank() &&
        parsedMonth != null && parsedMonth in 1..12 &&
        parsedDay != null && parsedDay in 1..30

    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text(stringResource(R.string.calendar_add_birthday)) },
        text = {
            Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                OutlinedTextField(
                    value = name,
                    onValueChange = { name = it },
                    label = { Text(stringResource(R.string.calendar_name)) },
                    singleLine = true,
                )
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    OutlinedTextField(
                        value = month,
                        onValueChange = { month = it.filter(Char::isDigit).take(2) },
                        label = { Text(stringResource(R.string.calendar_lunar_month)) },
                        singleLine = true,
                        isError = month.isNotEmpty() && (parsedMonth == null || parsedMonth !in 1..12),
                        keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number),
                        modifier = Modifier.weight(1f),
                    )
                    OutlinedTextField(
                        value = day,
                        onValueChange = { day = it.filter(Char::isDigit).take(2) },
                        label = { Text(stringResource(R.string.calendar_lunar_day)) },
                        singleLine = true,
                        isError = day.isNotEmpty() && (parsedDay == null || parsedDay !in 1..30),
                        keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number),
                        modifier = Modifier.weight(1f),
                    )
                }
            }
        },
        confirmButton = {
            TextButton(
                enabled = canSave,
                onClick = {
                    if (canSave && parsedMonth != null && parsedDay != null) {
                        onSave(name, parsedMonth, parsedDay)
                    }
                },
            ) { Text(stringResource(R.string.notes_save)) }
        },
        dismissButton = {
            TextButton(onClick = onDismiss) { Text(stringResource(R.string.notes_cancel)) }
        },
    )
}

@Composable
private fun EnglishScreen(state: CoolRunAppState) {
    val context = LocalContext.current
    val tts = remember { TtsSpeaker(context) }
    DisposableEffect(Unit) {
        onDispose { tts.shutdown() }
    }

    LazyColumn(
        modifier = Modifier.fillMaxSize(),
        contentPadding = PaddingValues(16.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        item(key = "english_summary") {
            SummaryCard(title = stringResource(R.string.english_progress)) {
                Text(
                    stringResource(R.string.english_known) + ": " + state.englishKnownIds.size +
                        " / " + EnglishSampleCatalog.items.size +
                        " · " + stringResource(R.string.english_favorite) + ": " + state.englishFavoriteIds.size,
                )
            }
        }
        items(EnglishSampleCatalog.items, key = { it.id }) { word ->
            val known = word.id in state.englishKnownIds
            val favorite = word.id in state.englishFavoriteIds
            Card(Modifier.fillMaxWidth()) {
                Column(Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Column(Modifier.weight(1f)) {
                            Text(word.word, style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
                            Text(
                                "${word.pronunciation} · ${word.partOfSpeech} · ${word.translation}",
                                style = MaterialTheme.typography.bodyMedium,
                            )
                        }
                    }
                    Text(word.example, style = MaterialTheme.typography.bodySmall)
                    Text(word.exampleTranslation, style = MaterialTheme.typography.bodySmall)
                    Row(horizontalArrangement = Arrangement.spacedBy(4.dp)) {
                        TextButton(onClick = { tts.speak(word.word) }) {
                            Text(stringResource(R.string.english_speak))
                        }
                        TextButton(onClick = { state.toggleEnglishKnown(word.id) }) {
                            Text(stringResource(if (known) R.string.english_marked else R.string.english_known_action))
                        }
                        TextButton(onClick = { state.toggleEnglishFavorite(word.id) }) {
                            Text((if (favorite) "★ " else "☆ ") + stringResource(R.string.english_favorite_action))
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun NotesScreen(state: CoolRunAppState) {
    var showAddDialog by remember { mutableStateOf(false) }
    val sortedNotes = remember(state.notes) {
        state.notes.sortedWith(compareByDescending<Note> { it.isPinned }.thenByDescending { it.updatedAt })
    }

    LazyColumn(
        modifier = Modifier.fillMaxSize(),
        contentPadding = PaddingValues(16.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        item(key = "notes_add_btn") {
            Button(onClick = { showAddDialog = true }, modifier = Modifier.fillMaxWidth()) {
                Text(stringResource(R.string.notes_add))
            }
        }
        if (sortedNotes.isEmpty()) {
            item(key = "notes_empty") {
                Text(stringResource(R.string.notes_empty), color = MaterialTheme.colorScheme.onSurfaceVariant)
            }
        }
        items(sortedNotes, key = { it.id }) { note ->
            Card(Modifier.fillMaxWidth()) {
                Column(Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Text(
                            text = note.title.ifBlank { stringResource(R.string.notes_title_hint) },
                            style = MaterialTheme.typography.titleMedium,
                            fontWeight = FontWeight.SemiBold,
                            modifier = Modifier.weight(1f),
                        )
                        if (note.isPinned) {
                            Text("★", color = MaterialTheme.colorScheme.primary)
                        }
                    }
                    if (note.body.isNotBlank()) {
                        Text(note.body, maxLines = 6, overflow = TextOverflow.Ellipsis)
                    }
                    Row {
                        TextButton(onClick = { state.toggleNotePin(note.id) }) {
                            Text(stringResource(if (note.isPinned) R.string.notes_unpin else R.string.notes_pin))
                        }
                        TextButton(onClick = { state.deleteNote(note.id) }) {
                            Text(stringResource(R.string.notes_delete))
                        }
                    }
                }
            }
        }
    }

    if (showAddDialog) {
        var title by remember { mutableStateOf("") }
        var body by remember { mutableStateOf("") }
        AlertDialog(
            onDismissRequest = { showAddDialog = false },
            title = { Text(stringResource(R.string.notes_add)) },
            text = {
                Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    OutlinedTextField(
                        value = title,
                        onValueChange = { title = it },
                        label = { Text(stringResource(R.string.notes_title_hint)) },
                        singleLine = true,
                    )
                    OutlinedTextField(
                        value = body,
                        onValueChange = { body = it },
                        label = { Text(stringResource(R.string.notes_body_hint)) },
                        minLines = 3,
                    )
                }
            },
            confirmButton = {
                TextButton(
                    enabled = title.isNotBlank() || body.isNotBlank(),
                    onClick = {
                        state.addNote(title, body)
                        showAddDialog = false
                    },
                ) { Text(stringResource(R.string.notes_save)) }
            },
            dismissButton = {
                TextButton(onClick = { showAddDialog = false }) {
                    Text(stringResource(R.string.notes_cancel))
                }
            },
        )
    }
}

@Composable
private fun ClipboardScreen(state: CoolRunAppState) {
    val context = LocalContext.current
    LazyColumn(
        modifier = Modifier.fillMaxSize(),
        contentPadding = PaddingValues(16.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        item(key = "clipboard_actions") {
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.spacedBy(8.dp),
            ) {
                Button(
                    onClick = {
                        val ok = state.readClipboard()
                        if (!ok) {
                            Toast.makeText(context, context.getString(R.string.clipboard_nothing), Toast.LENGTH_SHORT).show()
                        }
                    },
                    modifier = Modifier.weight(1f),
                ) { Text(stringResource(R.string.clipboard_read)) }
                OutlinedButton(
                    onClick = { state.selectedTab = AppTab.SETTINGS },
                    modifier = Modifier.weight(1f),
                ) { Text(stringResource(R.string.settings_clipboard)) }
            }
        }
        item(key = "clipboard_meta") {
            Text(
                text = stringResource(R.string.clipboard_limit) + ": " + state.clipboardLimit +
                    " · " + stringResource(R.string.clipboard_retention) + ": " +
                    if (state.clipboardRetentionDays == 0) {
                        stringResource(R.string.clipboard_retention_never)
                    } else {
                        stringResource(R.string.clipboard_retention_days, state.clipboardRetentionDays)
                    },
                style = MaterialTheme.typography.bodySmall,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
            )
        }
        if (state.clipboardEntries.isEmpty()) {
            item(key = "clipboard_empty") {
                Text(stringResource(R.string.clipboard_empty), color = MaterialTheme.colorScheme.onSurfaceVariant)
            }
        }
        items(state.clipboardEntries, key = { it.id }) { entry ->
            ClipboardEntryCard(
                entry = entry,
                imagesDir = state.clipboardImagesDir,
                onCopy = {
                    ClipboardPlatform.writeText(context, entry.text)
                    Toast.makeText(context, context.getString(R.string.clipboard_copied), Toast.LENGTH_SHORT).show()
                },
                onTogglePin = { state.toggleClipboardPin(entry.id) },
                onDelete = { state.deleteClipboardEntry(entry.id) },
            )
        }
    }
}

@Composable
private fun ClipboardEntryCard(
    entry: ClipboardEntry,
    imagesDir: File,
    onCopy: () -> Unit,
    onTogglePin: () -> Unit,
    onDelete: () -> Unit,
) {
    val thumbnail by produceState<Bitmap?>(initialValue = null, entry.imageFileName) {
        val name = entry.imageFileName
        value = if (entry.kind == ClipboardEntryKind.IMAGE && name != null) {
            withContext(Dispatchers.IO) {
                ClipboardRepository.safeImageFile(imagesDir, name)?.let {
                    ClipboardPlatform.loadThumbnail(it)
                }
            }
        } else {
            null
        }
    }

    Card(Modifier.fillMaxWidth()) {
        Column(Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
            thumbnail?.let { bmp ->
                val imageBitmap = remember(bmp) { bmp.asImageBitmap() }
                Image(
                    bitmap = imageBitmap,
                    contentDescription = entry.text,
                    contentScale = ContentScale.Crop,
                    modifier = Modifier
                        .fillMaxWidth()
                        .heightIn(max = 180.dp)
                        .clip(RoundedCornerShape(8.dp)),
                )
            }
            val title = when (entry.kind) {
                ClipboardEntryKind.IMAGE -> stringResource(R.string.clipboard_image_entry) +
                    " ${entry.imageWidth ?: 0}×${entry.imageHeight ?: 0}"
                ClipboardEntryKind.FILES -> stringResource(R.string.clipboard_files_entry) + ": " + entry.text
                ClipboardEntryKind.TEXT -> entry.text
            }
            Text(
                text = title,
                style = MaterialTheme.typography.bodyLarge,
                maxLines = 6,
                overflow = TextOverflow.Ellipsis,
            )
            Text(
                text = entry.copiedAt,
                style = MaterialTheme.typography.bodySmall,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
            )
            Row {
                if (entry.kind != ClipboardEntryKind.IMAGE) {
                    TextButton(onClick = onCopy) {
                        Text(stringResource(R.string.clipboard_copy))
                    }
                }
                TextButton(onClick = onTogglePin) {
                    Text(stringResource(if (entry.isPinned) R.string.clipboard_unpin else R.string.clipboard_pin))
                }
                TextButton(onClick = onDelete) {
                    Text(stringResource(R.string.clipboard_delete))
                }
            }
        }
    }
}

@Composable
private fun AiScreen(state: CoolRunAppState) {
    var input by remember { mutableStateOf("") }
    val listState = rememberLazyListState()

    LaunchedEffect(state.aiMessages.size) {
        if (state.aiMessages.isNotEmpty()) {
            listState.animateScrollToItem(state.aiMessages.lastIndex)
        }
    }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .imePadding()
            .padding(12.dp),
        verticalArrangement = Arrangement.spacedBy(8.dp),
    ) {
        Row(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.SpaceBetween,
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Text(
                text = state.aiModel.ifBlank { stringResource(R.string.settings_ai) },
                style = MaterialTheme.typography.labelLarge,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
            )
            TextButton(onClick = { state.clearAi() }) {
                Text(stringResource(R.string.ai_clear))
            }
        }
        if (state.aiError != null) {
            Text(
                text = stringResource(R.string.ai_error) + ": " + state.aiError,
                color = MaterialTheme.colorScheme.error,
                style = MaterialTheme.typography.bodySmall,
            )
        }
        if (state.aiMessages.isEmpty()) {
            Text(
                text = stringResource(R.string.ai_empty),
                color = MaterialTheme.colorScheme.onSurfaceVariant,
                modifier = Modifier.padding(16.dp),
            )
        }
        LazyColumn(
            state = listState,
            modifier = Modifier
                .weight(1f)
                .fillMaxWidth(),
            verticalArrangement = Arrangement.spacedBy(8.dp),
            contentPadding = PaddingValues(vertical = 4.dp),
        ) {
            items(state.aiMessages) { message ->
                val isUser = message.role == "user"
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = if (isUser) Arrangement.End else Arrangement.Start,
                ) {
                    Surface(
                        shape = MaterialTheme.shapes.medium,
                        color = if (isUser) {
                            MaterialTheme.colorScheme.primaryContainer
                        } else {
                            MaterialTheme.colorScheme.surfaceVariant
                        },
                    ) {
                        Text(
                            text = message.content,
                            modifier = Modifier.padding(10.dp),
                            style = MaterialTheme.typography.bodyMedium,
                        )
                    }
                }
            }
            if (state.aiLoading) {
                item {
                    Text(
                        text = stringResource(R.string.ai_thinking),
                        color = MaterialTheme.colorScheme.onSurfaceVariant,
                        modifier = Modifier.padding(8.dp),
                    )
                }
            }
        }
        Row(
            modifier = Modifier.fillMaxWidth(),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(8.dp),
        ) {
            OutlinedTextField(
                value = input,
                onValueChange = { input = it },
                placeholder = { Text(stringResource(R.string.ai_input_hint)) },
                modifier = Modifier.weight(1f),
                maxLines = 4,
            )
            IconButton(
                onClick = {
                    val prompt = input
                    if (prompt.isNotBlank()) {
                        input = ""
                        state.sendAiMessage(prompt) { failedPrompt ->
                            if (input.isBlank()) input = failedPrompt
                        }
                    }
                },
                enabled = !state.aiLoading && input.isNotBlank(),
            ) {
                Icon(Icons.AutoMirrored.Filled.Send, contentDescription = stringResource(R.string.ai_send))
            }
        }
    }
}

@Composable
private fun SettingsScreen(state: CoolRunAppState) {
    val context = LocalContext.current
    var baseUrl by remember(state.aiBaseUrl) { mutableStateOf(state.aiBaseUrl) }
    var model by remember(state.aiModel) { mutableStateOf(state.aiModel) }
    var apiKey by remember(state.aiApiKey) { mutableStateOf(state.aiApiKey) }
    var pendingImportJson by remember { mutableStateOf<String?>(null) }

    val exportLauncher = rememberLauncherForActivityResult(
        ActivityResultContracts.CreateDocument("application/json"),
    ) { uri ->
        if (uri != null) {
            state.scope.launch {
                val ok = runCatching {
                    val payload = state.exportBackup()
                    withContext(Dispatchers.IO) {
                        val stream = context.contentResolver.openOutputStream(uri) ?: error("Cannot open output")
                        stream.bufferedWriter(Charsets.UTF_8).use { it.write(payload) }
                    }
                }.isSuccess
                Toast.makeText(
                    context,
                    context.getString(if (ok) R.string.settings_export_success else R.string.settings_export_failed),
                    Toast.LENGTH_SHORT,
                ).show()
            }
        }
    }
    val importLauncher = rememberLauncherForActivityResult(
        ActivityResultContracts.OpenDocument(),
    ) { uri ->
        if (uri != null) {
            state.scope.launch {
                val text = withContext(Dispatchers.IO) {
                    runCatching {
                        context.contentResolver.openInputStream(uri)?.use { readBoundedUtf8(it, MAX_BACKUP_BYTES) }
                    }.getOrNull()
                }
                if (text == null) {
                    Toast.makeText(
                        context,
                        context.getString(R.string.settings_import_failed),
                        Toast.LENGTH_SHORT,
                    ).show()
                } else {
                    pendingImportJson = text
                }
            }
        }
    }

    ScreenColumn {
        Text(
            text = stringResource(R.string.settings_clipboard),
            style = MaterialTheme.typography.titleMedium,
            fontWeight = FontWeight.SemiBold,
        )
        Text(stringResource(R.string.clipboard_limit), style = MaterialTheme.typography.labelLarge)
        Row(
            modifier = Modifier.horizontalScroll(rememberScrollState()),
            horizontalArrangement = Arrangement.spacedBy(8.dp),
        ) {
            ClipboardLimits.HISTORY_LIMIT_OPTIONS.forEach { option ->
                FilterChip(
                    selected = state.clipboardLimit == option,
                    onClick = { state.updateClipboardLimit(option) },
                    label = { Text(option.toString()) },
                )
            }
        }
        Text(stringResource(R.string.clipboard_retention), style = MaterialTheme.typography.labelLarge)
        Row(
            modifier = Modifier.horizontalScroll(rememberScrollState()),
            horizontalArrangement = Arrangement.spacedBy(8.dp),
        ) {
            ClipboardLimits.MEDIA_RETENTION_OPTIONS.forEach { option ->
                FilterChip(
                    selected = state.clipboardRetentionDays == option,
                    onClick = { state.updateClipboardRetentionDays(option) },
                    label = {
                        Text(
                            if (option == 0) {
                                stringResource(R.string.clipboard_retention_never)
                            } else {
                                stringResource(R.string.clipboard_retention_days, option)
                            },
                        )
                    },
                )
            }
        }

        HorizontalDivider()

        Text(
            text = stringResource(R.string.settings_ai),
            style = MaterialTheme.typography.titleMedium,
            fontWeight = FontWeight.SemiBold,
        )
        OutlinedTextField(
            value = baseUrl,
            onValueChange = { baseUrl = it },
            label = { Text(stringResource(R.string.settings_ai_base_url)) },
            singleLine = true,
            modifier = Modifier.fillMaxWidth(),
        )
        OutlinedTextField(
            value = model,
            onValueChange = { model = it },
            label = { Text(stringResource(R.string.settings_ai_model)) },
            singleLine = true,
            modifier = Modifier.fillMaxWidth(),
        )
        OutlinedTextField(
            value = apiKey,
            onValueChange = { apiKey = it },
            label = { Text(stringResource(R.string.settings_ai_api_key)) },
            singleLine = true,
            visualTransformation = PasswordVisualTransformation(),
            modifier = Modifier.fillMaxWidth(),
        )
        Button(
            onClick = {
                val ok = state.updateAiConfig(baseUrl, model, apiKey)
                Toast.makeText(
                    context,
                    context.getString(if (ok) R.string.settings_save else R.string.settings_save_failed),
                    Toast.LENGTH_SHORT,
                ).show()
            },
            modifier = Modifier.fillMaxWidth(),
        ) { Text(stringResource(R.string.settings_save)) }

        HorizontalDivider()

        Text(
            text = stringResource(R.string.settings_backup),
            style = MaterialTheme.typography.titleMedium,
            fontWeight = FontWeight.SemiBold,
        )
        Row(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.spacedBy(8.dp),
        ) {
            Button(
                onClick = { exportLauncher.launch("coolrun-backup.json") },
                modifier = Modifier.weight(1f),
            ) { Text(stringResource(R.string.settings_export)) }
            OutlinedButton(
                onClick = { importLauncher.launch(arrayOf("application/json", "text/plain", "*/*")) },
                modifier = Modifier.weight(1f),
            ) { Text(stringResource(R.string.settings_import)) }
        }

        HorizontalDivider()

        Text(
            text = stringResource(R.string.settings_language),
            style = MaterialTheme.typography.titleMedium,
            fontWeight = FontWeight.SemiBold,
        )
        Text(stringResource(R.string.settings_language_desc), style = MaterialTheme.typography.bodyMedium)

        HorizontalDivider()

        Text(
            text = stringResource(R.string.settings_about),
            style = MaterialTheme.typography.titleMedium,
            fontWeight = FontWeight.SemiBold,
        )
        Text(
            text = stringResource(R.string.settings_version) + ": " + state.appVersion,
            style = MaterialTheme.typography.bodyMedium,
        )
        Text(
            text = stringResource(R.string.settings_about_desc),
            style = MaterialTheme.typography.bodySmall,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
        )
    }

    val importCandidate = pendingImportJson
    if (importCandidate != null) {
        AlertDialog(
            onDismissRequest = { pendingImportJson = null },
            title = { Text(stringResource(R.string.settings_import_confirm_title)) },
            text = { Text(stringResource(R.string.settings_import_confirm_message)) },
            confirmButton = {
                TextButton(
                    onClick = {
                        pendingImportJson = null
                        state.scope.launch {
                            val result = state.importBackup(importCandidate)
                            Toast.makeText(
                                context,
                                context.getString(
                                    if (result.isSuccess) R.string.settings_import_success else R.string.settings_import_failed,
                                ),
                                Toast.LENGTH_SHORT,
                            ).show()
                        }
                    },
                ) { Text(stringResource(R.string.common_ok)) }
            },
            dismissButton = {
                TextButton(onClick = { pendingImportJson = null }) {
                    Text(stringResource(R.string.common_cancel))
                }
            },
        )
    }
}

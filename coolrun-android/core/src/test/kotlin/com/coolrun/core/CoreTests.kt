package com.coolrun.core

import com.coolrun.core.backup.PortableBackupCodec
import com.coolrun.core.domain.ClipClassifier
import com.coolrun.core.domain.ClipKind
import com.coolrun.core.domain.ClipboardLimits
import com.coolrun.core.domain.ClipboardRetention
import com.coolrun.core.domain.EnglishSampleCatalog
import com.coolrun.core.domain.TechnicalIndicators
import com.coolrun.core.model.CalendarArchive
import com.coolrun.core.model.ClipboardArchive
import com.coolrun.core.model.ClipboardEntry
import com.coolrun.core.model.ClipboardEntryKind
import com.coolrun.core.model.NotesArchive
import com.coolrun.core.network.GoldPriceParser
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.File
import java.time.Instant

class CoreTests {
    private fun fixture(name: String): String {
        val candidates = buildList {
            System.getProperty("coolrun.fixtures.dir")?.let { add(File(it)) }
            add(File("../../tests/fixtures"))
            add(File("../tests/fixtures"))
            add(File("tests/fixtures"))
        }
        val dir = candidates.firstOrNull { it.isDirectory }
            ?: error("Fixture directory not found; candidates=$candidates")
        return File(dir, name).readText(Charsets.UTF_8)
    }

    @Test
    fun decodesNotesFixtureAndRoundTrips() {
        val archive = CoolRunJson.decodeFromString(NotesArchive.serializer(), fixture("notes.json"))
        assertEquals(1, archive.groups.size)
        assertEquals("Work", archive.groups.first().name)
        assertEquals(1, archive.notes.size)
        val note = archive.notes.first()
        assertEquals("Release checklist", note.title)
        assertEquals(archive.groups.first().id, note.groupID)
        assertFalse(note.isPinned)

        val encoded = CoolRunJson.encodeToString(NotesArchive.serializer(), archive)
        val decoded = CoolRunJson.decodeFromString(NotesArchive.serializer(), encoded)
        assertEquals(archive, decoded)
        assertFalse(encoded.contains("groupID") && encoded.contains("null"))
    }

    @Test
    fun decodesClipboardFixtureAndComputesKinds() {
        val archive = CoolRunJson.decodeFromString(ClipboardArchive.serializer(), fixture("clipboard_history.json"))
        assertEquals(1, archive.version)
        assertEquals(3, archive.entries.size)
        assertEquals(ClipboardEntryKind.TEXT, archive.entries[0].kind)
        assertTrue(archive.entries[0].isPinned)
        assertEquals(ClipboardEntryKind.IMAGE, archive.entries[1].kind)
        assertEquals(1600, archive.entries[1].imageWidth)
        assertEquals("Image 1600×900", archive.entries[1].text)
        assertEquals(ClipboardEntryKind.FILES, archive.entries[2].kind)
        assertEquals(listOf("/tmp/report.pdf"), archive.entries[2].filePaths)

        val encoded = CoolRunJson.encodeToString(ClipboardArchive.serializer(), archive)
        val decoded = CoolRunJson.decodeFromString(ClipboardArchive.serializer(), encoded)
        assertEquals(archive, decoded)
    }

    @Test
    fun decodesCalendarAndPortableBackupFixtures() {
        val calendar = CoolRunJson.decodeFromString(CalendarArchive.serializer(), fixture("calendar.json"))
        assertEquals(1, calendar.birthdays.size)
        assertEquals(8, calendar.birthdays.first().lunarMonth)
        assertEquals(15, calendar.birthdays.first().lunarDay)
        assertEquals(1, calendar.countdowns.size)
        assertEquals(2027, calendar.countdowns.first().targetYear)

        val backup = PortableBackupCodec.decode(fixture("portable_backup.json"))
        assertEquals(1, backup.schemaVersion)
        assertEquals("macos", backup.sourcePlatform)
        assertEquals("4.3.0", backup.appVersion)
        assertEquals(1, backup.notes.notes.size)
        assertEquals(1, backup.clipboard.entries.size)
        assertEquals(1, backup.calendar.countdowns.size)

        val roundTrip = PortableBackupCodec.decode(PortableBackupCodec.encode(backup))
        assertEquals(backup, roundTrip)
    }

    @Test
    fun createsPortableBackupForAndroid() {
        val backup = PortableBackupCodec.create(
            appVersion = "4.3.0",
            notes = NotesArchive(),
            clipboard = ClipboardArchive(),
            calendar = CalendarArchive(),
            exportedAt = "2026-12-30T00:00:00Z",
        )
        assertEquals(PortableBackupCodec.CURRENT_SCHEMA_VERSION, backup.schemaVersion)
        assertEquals("android", backup.sourcePlatform)
        val decoded = PortableBackupCodec.decode(PortableBackupCodec.encode(backup))
        assertEquals(backup, decoded)
    }

    @Test
    fun classifiesClipboardTextLikeOtherPlatforms() {
        assertEquals(ClipKind.LINK, ClipClassifier.kindOf("https://example.com/path"))
        assertEquals(ClipKind.COMMAND, ClipClassifier.kindOf("git status"))
        assertEquals(ClipKind.CODE, ClipClassifier.kindOf("func hello() {\n    return 1\n}"))
        assertEquals(ClipKind.NUMBER, ClipClassifier.kindOf("1,234.56"))
        assertEquals(ClipKind.TEXT, ClipClassifier.kindOf("hello world"))
        assertEquals(ClipKind.LONG, ClipClassifier.kindOf("line\n".repeat(10)))
    }

    @Test
    fun retentionKeepsPinnedAndDedupes() {
        val base = Instant.parse("2026-12-16T10:00:00Z")
        val entries = listOf(
            ClipboardEntry("1", "same", base.toString(), isPinned = false),
            ClipboardEntry("2", "same", base.plusSeconds(60).toString(), isPinned = true),
            ClipboardEntry("3", "other", base.plusSeconds(120).toString(), isPinned = false),
        )
        val retained = ClipboardRetention.retained(entries, limit = 1)
        assertEquals(1, retained.size)
        assertTrue(retained.first().isPinned)
        assertEquals("same", retained.first().text)
        assertEquals("1", retained.first().id)

        val expired = ClipboardEntry(
            id = "img",
            text = "Image 10×10",
            copiedAt = base.minusSeconds(8 * 86_400L).toString(),
            imageFileName = "a.png",
        )
        assertTrue(ClipboardRetention.isExpired(expired, 7, base))
        assertFalse(ClipboardRetention.isExpired(expired.copy(isPinned = true), 7, base))
        assertFalse(ClipboardRetention.isExpired(expired, 0, base))
    }

    @Test
    fun clampsLongClipboardText() {
        val longText = "a".repeat(ClipboardLimits.TEXT_BYTE_LIMIT + 10)
        val clamped = ClipboardLimits.clampedText(longText)
        assertTrue(clamped.endsWith("…"))
        assertEquals(ClipboardLimits.TEXT_BYTE_LIMIT + "…".toByteArray().size, clamped.toByteArray().size)
    }

    @Test
    fun goldIndicatorsMatchExpectedShape() {
        val prices = (1..40).map { 100.0 + it }
        val sma = TechnicalIndicators.sma(prices, 5)
        assertEquals(40, sma.size)
        assertEquals(null, sma[3])
        assertNotNull(sma[4])
        assertEquals(138.0, TechnicalIndicators.lastSma(prices, 5)!!, 0.0001)

        val rsi = TechnicalIndicators.lastRsi(prices, 14)
        assertNotNull(rsi)
        assertEquals(100.0, rsi!!, 0.0001)

        val macd = TechnicalIndicators.macd(prices)
        assertEquals(40, macd.macdLine.size)
        assertEquals(40, macd.signalLine.size)
        assertEquals(40, macd.histogram.size)
        assertNotNull(macd.macdLine.last())

        val bands = TechnicalIndicators.bollingerBands(prices, 5, 2.0)
        assertEquals(40, bands.upper.size)
        assertNotNull(bands.upper.last())
        assertTrue(bands.upper.last()!! > bands.middle.last()!!)
        assertTrue(bands.lower.last()!! < bands.middle.last()!!)
    }

    @Test
    fun parsesGoldPriceResponses() {
        val latest = """
            {
              "resultData": {
                "datas": {
                  "price": "615.20",
                  "yesterdayPrice": "610.00",
                  "upAndDownAmt": "5.20",
                  "upAndDownRate": "0.85%",
                  "demode": false,
                  "time": "1765872000000"
                }
              },
              "success": true,
              "resultCode": 0
            }
        """.trimIndent()
        val quote = GoldPriceParser.parseLatestQuote(latest)
        assertEquals(615.20, quote.cnyPerGram, 0.0001)
        assertEquals(610.0, quote.yesterdayPrice!!, 0.0001)
        assertEquals(5.20, quote.changeAmount!!, 0.0001)
        assertEquals(0.85, quote.changeRatePercent!!, 0.0001)
        assertEquals("JD-MS", quote.source)
        assertFalse(quote.isMarketClosed)

        val legacy = """
            {
              "resultData": {
                "code": "0000",
                "success": true,
                "data": {
                  "lastPrice": 612.5,
                  "tradeDateTime": {
                    "year": 2026, "monthValue": 12, "dayOfMonth": 16,
                    "hour": 10, "minute": 0, "second": 0
                  }
                }
              },
              "success": true,
              "resultCode": 0,
              "resultMsg": ""
            }
        """.trimIndent()
        val legacyQuote = GoldPriceParser.parseLegacyQuote(legacy)
        assertEquals(612.5, legacyQuote.cnyPerGram, 0.0001)
        assertEquals("2026-12-16T02:00:00Z", legacyQuote.updatedAt)
        assertEquals("JDJY", legacyQuote.source)
    }

    @Test
    fun englishSampleCatalogIsComplete() {
        assertEquals(30, EnglishSampleCatalog.items.size)
        assertTrue(EnglishSampleCatalog.items.any { it.word == "apple" })
        assertTrue(EnglishSampleCatalog.items.all { it.id.startsWith("android-sample-") })
    }

    @Test
    fun clampsUtf8WithoutCorruptingMultibyteChars() {
        val chinese = "中".repeat(ClipboardLimits.TEXT_BYTE_LIMIT / 3 + 10)
        val clamped = ClipboardLimits.clampedText(chinese)
        assertTrue(clamped.endsWith("…"))
        assertFalse(clamped.contains('\uFFFD'))
        val body = clamped.removeSuffix("…")
        assertTrue(body.toByteArray(Charsets.UTF_8).size <= ClipboardLimits.TEXT_BYTE_LIMIT)
        assertTrue(body.all { it == '中' })

        val emoji = "🚀".repeat(ClipboardLimits.TEXT_BYTE_LIMIT / 4 + 10)
        val clampedEmoji = ClipboardLimits.clampedText(emoji)
        assertFalse(clampedEmoji.contains('\uFFFD'))
        assertTrue(clampedEmoji.removeSuffix("…").toByteArray(Charsets.UTF_8).size <= ClipboardLimits.TEXT_BYTE_LIMIT)
    }

    @Test
    fun classifiesCurrencyAsNumberNotCommand() {
        assertEquals(ClipKind.NUMBER, ClipClassifier.kindOf("$99.99"))
        assertEquals(ClipKind.NUMBER, ClipClassifier.kindOf("$1,234.56"))
        assertEquals(ClipKind.COMMAND, ClipClassifier.kindOf("$ ls -la"))
    }

    @Test
    fun lastSmaHandlesInvalidPeriod() {
        val prices = listOf(100.0, 101.0, 102.0)
        assertEquals(null, TechnicalIndicators.lastSma(prices, 0))
        assertEquals(null, TechnicalIndicators.lastSma(prices, -5))
    }

    @Test
    fun clipboardRepositoryBlocksPathTraversalAndCleansOrphanImages() {
        val tempRoot = java.nio.file.Files.createTempDirectory("coolrun-core-test").toFile()
        try {
            val imagesDir = File(tempRoot, "clipboard_images").apply { mkdirs() }
            val secretFile = File(tempRoot, "notes.json").apply { writeText("keep-me") }
            val img1 = File(imagesDir, "img1.png").apply { writeBytes(byteArrayOf(1, 2, 3)) }
            val img2 = File(imagesDir, "img2.png").apply { writeBytes(byteArrayOf(4, 5, 6)) }

            val repo = com.coolrun.core.data.ClipboardRepository(
                com.coolrun.core.data.jsonFileStore(File(tempRoot, "clipboard_history.json")),
                imagesDir,
            )
            repo.entryLimit = 1
            repo.addImage("img1.png", 10, 10, Instant.parse("2026-12-30T00:00:00Z"))
            assertTrue(img1.exists())

            // Adding a newer image evicts img1 and must clean up img1.png from disk.
            repo.addImage("img2.png", 20, 20, Instant.parse("2026-12-30T00:01:00Z"))
            assertFalse(img1.exists())
            assertTrue(img2.exists())

            // Importing malicious path traversal imageFileName must be sanitized and must NOT delete ../notes.json.
            val malicious = ClipboardArchive(
                version = 1,
                entries = listOf(
                    ClipboardEntry(
                        id = "bad",
                        text = "Image 1×1",
                        copiedAt = "2026-12-30T00:02:00Z",
                        imageFileName = "../notes.json",
                        imageWidth = 1,
                        imageHeight = 1,
                    ),
                ),
            )
            repo.replaceAll(malicious)
            assertEquals(null, repo.entries.first().imageFileName)
            assertFalse(img2.exists())
            repo.delete("bad")
            assertTrue(secretFile.exists())
            assertEquals("keep-me", secretFile.readText())
        } finally {
            tempRoot.deleteRecursively()
        }
    }

    @Test
    fun calendarRepositoryClampsSchemaBounds() {
        val tempRoot = java.nio.file.Files.createTempDirectory("coolrun-cal-test").toFile()
        try {
            val repo = com.coolrun.core.data.CalendarRepository(
                com.coolrun.core.data.jsonFileStore(File(tempRoot, "calendar.json")),
            )
            val cd = repo.addCountdown(name = "Test", month = 15, day = 99, targetYear = 9999)
            assertEquals(12, cd.month)
            assertEquals(31, cd.day)
            assertEquals(2200, cd.targetYear)

            val bd = repo.addBirthday(name = "Bday", lunarMonth = 0, lunarDay = 40)
            assertEquals(1, bd.lunarMonth)
            assertEquals(30, bd.lunarDay)
        } finally {
            tempRoot.deleteRecursively()
        }
    }
}

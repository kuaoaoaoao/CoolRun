import XCTest
@testable import CoolRunCore

@MainActor
final class CoolRunCoreTests: XCTestCase {
    // MARK: - 技术指标

    func testSMAAndRSI() throws {
        let prices: [Double] = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10]
        XCTAssertEqual(TechnicalIndicators.lastSMA(prices: prices, period: 5), 8)
        let rsi = try XCTUnwrap(TechnicalIndicators.lastRSI(prices: prices, period: 5))
        XCTAssertEqual(rsi, 100, accuracy: 0.0001)
    }

    func testMACDAndBollingerShape() {
        let prices = (1...40).map { Double($0) }
        let macd = TechnicalIndicators.macd(prices: prices)
        XCTAssertEqual(macd.macdLine.count, prices.count)
        let bands = TechnicalIndicators.bollingerBands(prices: prices)
        XCTAssertEqual(bands.upper.count, prices.count)
        XCTAssertEqual(bands.middle.count, prices.count)
        XCTAssertEqual(bands.lower.count, prices.count)
        XCTAssertEqual(TechnicalIndicators.maxDrawdown(prices: prices), 0)
    }

    // MARK: - 农历

    func testLunarConversion() throws {
        let date = try XCTUnwrap(
            Calendar(identifier: .gregorian).date(from: DateComponents(year: 2026, month: 2, day: 17))
        )
        let lunar = LunarCalendar.convertSolarToLunar(date: date)
        XCTAssertEqual(lunar.month, 1)
        XCTAssertEqual(lunar.day, 1)
        XCTAssertEqual(lunar.festival, "春节")
    }

    // MARK: - 剪切板

    func testClipboardRetentionPrefersPinnedEntries() {
        let pinned = ClipboardHistoryEntry(
            id: UUID(),
            text: "keep pinned",
            copiedAt: Date(timeIntervalSince1970: 0),
            isPinned: true
        )
        let entries = [pinned] + (1...205).map { index in
            ClipboardHistoryEntry(
                id: UUID(),
                text: "clip \(index)",
                copiedAt: Date(timeIntervalSince1970: TimeInterval(index)),
                isPinned: false
            )
        }
        let retained = ClipboardRetention.retained(entries, limit: 200)
        XCTAssertEqual(retained.count, 200)
        XCTAssertTrue(retained.contains(where: { $0.id == pinned.id }))
        XCTAssertFalse(retained.contains(where: { $0.text == "clip 1" }))
    }

    func testClipboardClassifierAndExpiry() {
        XCTAssertEqual(ClipClassifier.kind(of: "https://example.com/a"), .link)
        XCTAssertEqual(ClipClassifier.kind(of: "git status"), .command)
        let oldImage = ClipboardHistoryEntry(
            id: UUID(),
            text: "Image 4×3",
            copiedAt: Date(timeIntervalSince1970: 0),
            imageFileName: "a.png",
            imageWidth: 4,
            imageHeight: 3
        )
        let now = Date(timeIntervalSince1970: 8 * 86_400)
        XCTAssertTrue(ClipboardRetention.isExpired(oldImage, retentionDays: 7, now: now))
        XCTAssertFalse(ClipboardRetention.isExpired(oldImage, retentionDays: 0, now: now))
        var pinned = oldImage
        pinned.isPinned = true
        XCTAssertFalse(ClipboardRetention.isExpired(pinned, retentionDays: 7, now: now))
        let text = ClipboardHistoryEntry(id: UUID(), text: "hello", copiedAt: Date(timeIntervalSince1970: 0))
        XCTAssertFalse(ClipboardRetention.isExpired(text, retentionDays: 7, now: now))
    }

    private func fixtureURL(_ name: String) -> URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // CoolRunCoreTests
            .deletingLastPathComponent() // Tests
            .deletingLastPathComponent() // CoolRunCore
            .deletingLastPathComponent() // repo root
            .appendingPathComponent("tests/fixtures/\(name)")
    }

    private func decodeFixture<T: Decodable>(_ type: T.Type, _ name: String) throws -> T {
        let data = try Data(contentsOf: fixtureURL(name))
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(type, from: data)
    }

    func testDecodesSharedClipboardFixture() throws {
        let data = try Data(contentsOf: fixtureURL("clipboard_history.json"))
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let archive = try decoder.decode(ClipboardHistoryArchive.self, from: data)
        XCTAssertEqual(archive.version, 1)
        XCTAssertEqual(archive.entries.count, 3)
        XCTAssertEqual(archive.entries.map(\.kind), [.text, .image, .files])
        XCTAssertEqual(archive.entries[0].text, "https://example.com")
        XCTAssertEqual(archive.entries[1].imageFileName, "example.png")
        XCTAssertEqual(archive.entries[2].filePaths, ["/tmp/report.pdf"])
    }

    func testClampedTextAddsMarker() {
        let text = String(repeating: "a", count: ClipboardLimits.textByteLimit + 10)
        let clamped = ClipboardLimits.clampedText(text, marker: "…")
        XCTAssertTrue(clamped.hasSuffix("…"))
        XCTAssertEqual(clamped.utf8.count, ClipboardLimits.textByteLimit + "…".utf8.count)
    }

    private struct CalendarFixture: Codable {
        let birthdays: [Birthday]
        let countdowns: [CountdownEvent]
    }

    private struct PortableBackupFixture: Codable {
        struct Notes: Codable {
            let version: Int
            let groups: [NoteGroupRecord]
            let notes: [NoteRecord]
        }
        struct Clipboard: Codable {
            let version: Int
            let entries: [ClipboardHistoryEntry]
        }
        let schemaVersion: Int
        let exportedAt: Date
        let appVersion: String
        let sourcePlatform: String
        let notes: Notes
        let clipboard: Clipboard
        let calendar: CalendarFixture
    }

    func testDecodesSharedNotesAndPortableBackupFixtures() throws {
        let archive = try decodeFixture(NotesArchive.self, "notes.json")
        XCTAssertEqual(archive.version, 1)
        XCTAssertEqual(archive.groups.map(\.name), ["Work"])
        XCTAssertEqual(archive.notes.map(\.title), ["Release checklist"])
        XCTAssertEqual(archive.notes.first?.groupID, archive.groups.first?.id)

        let backup = try decodeFixture(PortableBackupFixture.self, "portable_backup.json")
        XCTAssertEqual(backup.schemaVersion, 1)
        XCTAssertEqual(backup.appVersion, "4.3.0")
        XCTAssertEqual(backup.sourcePlatform, "macos")
        XCTAssertEqual(backup.notes.notes.count, 1)
        XCTAssertEqual(backup.clipboard.entries.count, 1)
        XCTAssertEqual(backup.calendar.birthdays.count, 1)
        XCTAssertEqual(backup.calendar.countdowns.count, 1)
    }

    func testDecodesSharedCalendarFixtureAndRules() throws {
        let fixture = try decodeFixture(CalendarFixture.self, "calendar.json")
        let birthday = try XCTUnwrap(fixture.birthdays.first)
        XCTAssertEqual(birthday.lunarDateString, "八月十五")
        let event = try XCTUnwrap(fixture.countdowns.first)
        XCTAssertEqual(event.name, "Launch")
        XCTAssertFalse(event.repeatsAnnually)
        let before = try XCTUnwrap(Calendar(identifier: .gregorian).date(from: DateComponents(year: 2026, month: 6, day: 1)))
        let target = try XCTUnwrap(Calendar(identifier: .gregorian).date(from: DateComponents(year: 2027, month: 6, day: 7)))
        XCTAssertNotNil(event.nextOccurrence(after: before))
        XCTAssertTrue(event.occurs(on: target))
    }

    func testNotesStoreCrudAndReload() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("CoolRunCoreTests.\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let fileURL = directory.appendingPathComponent("notes.json")

        let store = NotesStore(fileURL: fileURL)
        let group = try XCTUnwrap(store.addGroup(name: "Work", now: Date(timeIntervalSince1970: 100)))
        let note = try XCTUnwrap(store.saveNote(
            title: "",
            body: "\nFirst line\nSecond line",
            groupID: group.id,
            now: Date(timeIntervalSince1970: 200)
        ))
        XCTAssertEqual(note.title, "First line")
        store.togglePin(id: note.id, now: Date(timeIntervalSince1970: 300))
        XCTAssertEqual(store.filteredNotes(group: .group(group.id), query: "second").map(\.id), [note.id])

        let reloaded = NotesStore(fileURL: fileURL)
        XCTAssertEqual(reloaded.groups.map(\.name), ["Work"])
        XCTAssertEqual(reloaded.notes.first?.id, note.id)
        XCTAssertEqual(reloaded.notes.first?.isPinned, true)
        XCTAssertEqual(reloaded.notes.first?.title, "First line")
    }

    func testGoldRecordsCodableRoundTrip() throws {
        let price = GoldPriceRecord(price: 702.16, timestamp: Date(timeIntervalSince1970: 1_000), source: "CZB-JCJ")
        let trade = GoldTradeRecord(date: Date(timeIntervalSince1970: 2_000), grams: 2.5, pricePerGram: 690, note: "buy")
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        XCTAssertEqual(try decoder.decode(GoldPriceRecord.self, from: encoder.encode(price)), price)
        XCTAssertEqual(try decoder.decode(GoldTradeRecord.self, from: encoder.encode(trade)), trade)
        XCTAssertEqual(trade.amount, 1725, accuracy: 0.0001)
        XCTAssertTrue(trade.isBuy)
    }

    func testLocalizedStringAndDefaultLanguage() {
        XCTAssertEqual(
            LocalizedString.l(.chinese, en: "Delete", zh: "删除", ja: "削除", ko: "삭제"),
            "删除"
        )
        XCTAssertEqual(
            LocalizedString.l(.korean, en: "Delete", zh: "删除", ja: "削除", ko: "삭제"),
            "삭제"
        )
        let previous = LocalizationDefaults.currentLanguage
        LocalizationDefaults.currentLanguage = .english
        XCTAssertEqual(LocalizedString.common("delete"), "Delete")
        LocalizationDefaults.currentLanguage = previous
    }

    func testEnglishProgressStorePersistsAndSummarizes() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("CoolRunCoreTests.English.\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let fileURL = directory.appendingPathComponent("progress.json")

        let calendar = Calendar(identifier: .gregorian)
        let day = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 12, day: 17)))
        let store = EnglishProgressStore(persistenceURL: fileURL)
        store.recordShown("word-1", at: day, calendar: calendar)
        store.setMastery(.mastered, for: "word-1", at: day, calendar: calendar)
        XCTAssertTrue(store.toggleFavorite("word-1"))

        let summary = store.summary(dailyTarget: 10, on: day, calendar: calendar)
        XCTAssertEqual(summary.learnedCount, 1)
        XCTAssertEqual(summary.masteredCount, 1)
        XCTAssertEqual(summary.streak, 1)

        let reloaded = EnglishProgressStore(persistenceURL: fileURL)
        XCTAssertEqual(reloaded.records["word-1"]?.mastery, .mastered)
        XCTAssertEqual(reloaded.records["word-1"]?.isFavorite, true)
        XCTAssertEqual(reloaded.records["word-1"]?.viewCount, 1)
    }

    func testGoldAnalysisSnapshotAndSignal() throws {
        let prices = (0..<80).map { 600 + Double($0) * 0.5 }
        let snapshot = TechnicalIndicators.buildSnapshot(prices: prices, currentPrice: try XCTUnwrap(prices.last))
        XCTAssertNotNil(snapshot.sma20)
        XCTAssertNotNil(snapshot.rsi14)
        XCTAssertEqual(snapshot.rsiState, .extremelyOverbought)
        let signal = TradingSignalEngine.generateSignal(
            prices: prices,
            currentPrice: try XCTUnwrap(prices.last),
            snapshot: snapshot,
            lang: .english
        )
        XCTAssertEqual(signal.direction, .buy)
        XCTAssertFalse(signal.reasons.isEmpty)
    }

    func testGoldDailyNormalizerAndWeeklyDraftAreDeterministic() throws {
        let calendar = Calendar.goldShanghai
        let start = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 6, day: 1, hour: 12)))
        let points = (0..<150).map { index in
            GoldRemotePricePoint(
                price: 600 + Double(index) * 0.2,
                timestamp: calendar.date(byAdding: .day, value: index, to: start) ?? start
            )
        }
        let quality = GoldDailyCloseNormalizer.normalize(points: points, now: start.addingTimeInterval(150 * 86_400))
        XCTAssertEqual(quality.closes.count, 150)
        XCTAssertEqual(quality.rejectedCount, 0)

        let input = GoldWeeklyForecastEngineInput(
            closes: quality.closes,
            startPrice: 630,
            generatedAt: start,
            targetDate: start.addingTimeInterval(7 * 86_400),
            seed: 42
        )
        let first = try XCTUnwrap(GoldWeeklyForecastEngine.makeDraft(input))
        let second = try XCTUnwrap(GoldWeeklyForecastEngine.makeDraft(input))
        XCTAssertEqual(first, second)
        XCTAssertEqual(first.direction, .up)
    }

    func testLunarNewYearsEveHandles29DayTwelfthMonth() throws {
        let calendar = Calendar(identifier: .gregorian)
        // 2025-2029 连续五年腊月只有 29 天，除夕均在腊月二十九
        let expectedEves: [(Int, Int, Int)] = [
            (2025, 1, 28),
            (2026, 2, 16),
            (2027, 2, 5),
            (2028, 1, 25),
            (2029, 2, 12),
        ]
        for (year, month, day) in expectedEves {
            let date = try XCTUnwrap(calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12)))
            let lunar = LunarCalendar.convertSolarToLunar(date: date)
            XCTAssertEqual(lunar.festival, "除夕", "\(year)-\(month)-\(day) 应识别为除夕")
        }
    }

    func testSolarTermDates2026And2027AndFestivalOverlap() throws {
        let calendar = Calendar(identifier: .gregorian)
        let checks: [(Int, Int, Int, String)] = [
            (2024, 10, 8, "寒露"),
            (2024, 12, 21, "冬至"),
            (2025, 2, 3, "立春"),
            (2025, 10, 8, "寒露"),
            (2026, 2, 18, "雨水"),
            (2026, 4, 5, "清明"),
            (2026, 10, 8, "寒露"),
            (2026, 10, 23, "霜降"),
            (2026, 12, 7, "大雪"),
            (2026, 12, 22, "冬至"),
            (2027, 3, 6, "惊蛰"),
            (2027, 3, 21, "春分"),
            (2027, 8, 8, "立秋"),
            (2027, 10, 8, "寒露"),
            (2027, 12, 22, "冬至"),
            (2035, 12, 22, "冬至"),
        ]
        for (year, month, day, expected) in checks {
            let date = try XCTUnwrap(calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12)))
            let lunar = LunarCalendar.convertSolarToLunar(date: date)
            XCTAssertEqual(lunar.solarTerm, expected, "\(year)-\(month)-\(day) 节气应为 \(expected)")
        }

        // 2020-10-01 中秋节与国庆节撞期，两者都应保留
        let overlap = try XCTUnwrap(calendar.date(from: DateComponents(year: 2020, month: 10, day: 1, hour: 12)))
        XCTAssertEqual(LunarCalendar.convertSolarToLunar(date: overlap).festival, "中秋节/国庆节")
    }

    // MARK: - watchOS / Widget 同步合并

    func testWatchSnapshotMergePreservesUnsyncedNoteAndFresherQuote() {
        let t0 = Date(timeIntervalSince1970: 1_000)
        let t1 = Date(timeIntervalSince1970: 2_000)
        let t2 = Date(timeIntervalSince1970: 3_000)

        let sharedID = UUID()
        let unsyncedID = UUID()
        let staleLocalID = UUID()

        var local = WatchSnapshot(
            generatedAt: t1,
            goldQuote: GoldPriceQuote(cnyPerGram: 620, updatedAt: t2, source: "Watch"),
            goldRecords: [GoldPriceRecord(price: 620, timestamp: t2, source: "Watch")],
            notes: [
                NoteRecord(id: sharedID, title: "Old", body: "Old body", groupID: nil, isPinned: false, createdAt: t0, updatedAt: t0),
                NoteRecord(id: unsyncedID, title: "Quick", body: "From watch", groupID: nil, isPinned: false, createdAt: t2, updatedAt: t2),
                NoteRecord(id: staleLocalID, title: "Deleted", body: "On phone", groupID: nil, isPinned: false, createdAt: t0, updatedAt: t0),
            ]
        )

        let incoming = WatchSnapshot(
            generatedAt: t1,
            goldQuote: GoldPriceQuote(cnyPerGram: 615, updatedAt: t0, source: "Phone"),
            goldRecords: [GoldPriceRecord(price: 615, timestamp: t0, source: "Phone")],
            notes: [
                NoteRecord(id: sharedID, title: "New", body: "New body", groupID: nil, isPinned: true, createdAt: t0, updatedAt: t1),
            ]
        )

        local.mergeIncoming(incoming)
        XCTAssertEqual(local.goldQuote?.cnyPerGram, 620)
        XCTAssertEqual(local.goldRecords.map(\.price), [615, 620])
        XCTAssertEqual(local.notes.map(\.id), [sharedID, unsyncedID])
        XCTAssertEqual(local.notes.first?.title, "New")
    }

    func testCountdownUpcomingAndWidgetSnapshotMake() throws {
        let calendar = Calendar(identifier: .gregorian)
        let now = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 6, day: 1, hour: 12)))
        let later = CountdownEvent(name: "Later", isLunar: false, month: 6, day: 10, repeatsAnnually: false, targetYear: 2026)
        let sooner = CountdownEvent(name: "Sooner", isLunar: false, month: 6, day: 3, repeatsAnnually: false, targetYear: 2026)

        let upcoming = CountdownEvent.upcoming(from: [later, sooner], now: now)
        XCTAssertEqual(upcoming.map(\.event.name), ["Sooner", "Later"])
        XCTAssertEqual(upcoming.map(\.days), [2, 9])

        let widget = WidgetSnapshot.make(
            goldQuote: GoldPriceQuote(cnyPerGram: 612.5, updatedAt: now, changeAmount: 1.5, changeRatePercent: nil, source: "Test"),
            lastRecord: nil,
            nextCountdown: nil,
            english: EnglishDailySummary(learnedCount: 3, dailyTarget: 10, masteredCount: 5, streak: 2),
            notesCount: 7,
            updatedAt: now
        )
        XCTAssertEqual(widget.goldPrice, 612.5)
        XCTAssertNil(widget.goldRate)
        XCTAssertNil(widget.countdownDays)
        XCTAssertEqual(widget.notesCount, 7)
    }
}

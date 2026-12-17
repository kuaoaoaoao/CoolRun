import CoolRunCore
import AppKit
import XCTest
@testable import CoolRun

@MainActor
final class PersonalToolsTests: XCTestCase {
    func testBodyOnlyNoteDerivesTitleFromFirstNonemptyLine() {
        let title = NotesStore.resolvedTitle(
            title: "   ",
            body: "\n  Pick up the package  \nTracking number 123"
        )

        XCTAssertEqual(title, "Pick up the package")
    }

    func testDeletingGroupMovesNotesToUngrouped() throws {
        let store = NotesStore(fileURL: nil)
        let group = try XCTUnwrap(store.addGroup(name: "Work"))
        let note = try XCTUnwrap(store.saveNote(
            title: "Release checklist",
            body: "Build and verify",
            groupID: group.id
        ))

        store.deleteGroup(id: group.id)

        XCTAssertTrue(store.groups.isEmpty)
        XCTAssertNil(store.notes.first(where: { $0.id == note.id })?.groupID)
        XCTAssertEqual(store.filteredNotes(group: .ungrouped, query: "release").map(\.id), [note.id])
    }

    func testNotesPersistAndKeepGroupFilteringAndPinnedOrder() throws {
        let context = try makeTemporaryFile(named: "notes.json")
        defer { try? FileManager.default.removeItem(at: context.directoryURL) }
        let store = NotesStore(fileURL: context.fileURL)
        let work = try XCTUnwrap(store.addGroup(name: "Work", now: Date(timeIntervalSince1970: 100)))
        let personal = try XCTUnwrap(store.addGroup(name: "Personal", now: Date(timeIntervalSince1970: 101)))
        let older = try XCTUnwrap(store.saveNote(
            title: "Older",
            body: "Contains release keyword",
            groupID: work.id,
            now: Date(timeIntervalSince1970: 200)
        ))
        let newer = try XCTUnwrap(store.saveNote(
            title: "Newer release",
            body: "Second item",
            groupID: work.id,
            now: Date(timeIntervalSince1970: 300)
        ))
        _ = store.saveNote(
            title: "Other group release",
            body: "Must not leak into the Work filter",
            groupID: personal.id,
            now: Date(timeIntervalSince1970: 400)
        )
        store.togglePin(id: older.id, now: Date(timeIntervalSince1970: 500))

        let reloaded = NotesStore(fileURL: context.fileURL)

        XCTAssertEqual(reloaded.groups.count, 2)
        XCTAssertEqual(
            reloaded.filteredNotes(group: .group(work.id), query: "release").map(\.id),
            [older.id, newer.id]
        )
        XCTAssertTrue(reloaded.notes.first(where: { $0.id == older.id })?.isPinned == true)
    }

    func testClipboardDeduplicatesAndRefreshesExistingEntry() throws {
        let context = makeClipboardStore()
        defer { context.defaults.removePersistentDomain(forName: context.suiteName) }
        let store = context.store
        let firstDate = Date(timeIntervalSince1970: 1_000)
        let secondDate = Date(timeIntervalSince1970: 2_000)

        store.ingest("same text", at: firstDate)
        let originalID = try XCTUnwrap(store.entries.first?.id)
        store.togglePin(id: originalID)
        store.ingest("same text", at: secondDate)

        XCTAssertEqual(store.entries.count, 1)
        XCTAssertEqual(store.entries[0].id, originalID)
        XCTAssertEqual(store.entries[0].copiedAt, secondDate)
        XCTAssertTrue(store.entries[0].isPinned)
    }

    func testImportMergesNoteGroupsAndKeepsLocalEditsOnRepeatedImport() throws {
        let source = NotesStore(fileURL: nil)
        let importedGroup = try XCTUnwrap(source.addGroup(name: "Work"))
        let imported = try XCTUnwrap(source.saveNote(title: "Imported", body: "Body", groupID: importedGroup.id))
        source.togglePin(id: imported.id)
        let backup = DataArchive(
            version: 4,
            exportedAt: Date(),
            appVersion: "4.2.0",
            birthdays: [],
            countdownEvents: nil,
            englishProgress: nil,
            goldPriceRecords: [],
            goldPredictionLearningRecords: [],
            goldTrades: nil,
            appSettings: nil,
            goldWeeklyForecastRecords: nil,
            notesArchive: source.backupArchive
        )
        let decoded = try JSONDecoder().decode(DataArchive.self, from: JSONEncoder().encode(backup))
        let archive = try XCTUnwrap(decoded.notesArchive)

        let target = NotesStore(fileURL: nil)
        let localGroup = try XCTUnwrap(target.addGroup(name: "work"))
        try target.mergeBackup(archive)
        XCTAssertEqual(target.groups, [localGroup])
        XCTAssertEqual(target.notes.first?.groupID, localGroup.id)
        XCTAssertTrue(try XCTUnwrap(target.notes.first).isPinned)

        _ = target.saveNote(id: imported.id, title: "Local edit", body: "Body", groupID: localGroup.id)
        try target.mergeBackup(archive)
        XCTAssertEqual(target.notes.map(\.title), ["Local edit"])
    }

    func testClipboardRetentionPrefersPinnedEntries() {
        let oldestPinned = ClipboardHistoryEntry(
            id: UUID(),
            text: "keep pinned",
            copiedAt: Date(timeIntervalSince1970: 0),
            isPinned: true
        )
        let entries = [oldestPinned] + (1...205).map { index in
            ClipboardHistoryEntry(
                id: UUID(),
                text: "clip \(index)",
                copiedAt: Date(timeIntervalSince1970: TimeInterval(index)),
                isPinned: false
            )
        }

        let retained = ClipboardHistoryStore.retained(entries, limit: 200)

        XCTAssertEqual(retained.count, 200)
        XCTAssertTrue(retained.contains(where: { $0.id == oldestPinned.id }))
        XCTAssertFalse(retained.contains(where: { $0.text == "clip 1" }))
    }

    func testClipboardPauseSkipsChangesAndResumeCapturesNewText() {
        let context = makeClipboardStore()
        defer { context.defaults.removePersistentDomain(forName: context.suiteName) }
        let store = context.store

        store.setMonitoringEnabled(false)
        context.pasteboard.clearContents()
        context.pasteboard.setString("copied while paused", forType: .string)
        store.capturePasteboardChangeIfNeeded()
        XCTAssertTrue(store.entries.isEmpty)

        store.setMonitoringEnabled(true)
        context.pasteboard.clearContents()
        context.pasteboard.setString("copied after resume", forType: .string)
        store.capturePasteboardChangeIfNeeded()
        XCTAssertEqual(store.entries.map(\.text), ["copied after resume"])
    }

    func testClipboardSkipsConfidentialAndTransientText() {
        let context = makeClipboardStore()
        defer { context.defaults.removePersistentDomain(forName: context.suiteName) }

        for type in ["org.nspasteboard.ConcealedType", "org.nspasteboard.TransientType", "com.agilebits.onepassword"] {
            let item = NSPasteboardItem()
            item.setString("example text", forType: .string)
            item.setData(Data(), forType: NSPasteboard.PasteboardType(type))
            context.pasteboard.clearContents()
            XCTAssertTrue(context.pasteboard.writeObjects([item]))
            context.store.capturePasteboardChangeIfNeeded()
            XCTAssertTrue(context.store.entries.isEmpty, type)
        }

        context.pasteboard.clearContents()
        context.pasteboard.setString("ordinary copy", forType: .string)
        context.store.capturePasteboardChangeIfNeeded()
        XCTAssertEqual(context.store.entries.map(\.text), ["ordinary copy"])
    }

    func testClipboardPersistsHistoryPreferenceAndFullCopy() throws {
        let fileContext = try makeTemporaryFile(named: "clipboard.json")
        defer { try? FileManager.default.removeItem(at: fileContext.directoryURL) }
        let context = makeClipboardStore(fileURL: fileContext.fileURL)
        defer { context.defaults.removePersistentDomain(forName: context.suiteName) }
        let text = "First line\nSecond line with full content"

        context.store.ingest(text, at: Date(timeIntervalSince1970: 1_000))
        let entryID = try XCTUnwrap(context.store.entries.first?.id)
        context.store.togglePin(id: entryID)
        context.store.setMonitoringEnabled(false)
        // 落盘在后台队列上，读文件之前要先等它写完。
        context.store.flushPendingWrites()

        let reloaded = ClipboardHistoryStore(
            fileURL: fileContext.fileURL,
            userDefaults: context.defaults,
            pasteboard: context.pasteboard
        )
        XCTAssertFalse(reloaded.isMonitoringEnabled)
        XCTAssertEqual(reloaded.entries.first?.text, text)
        XCTAssertTrue(reloaded.entries.first?.isPinned == true)

        reloaded.copyToPasteboard(id: entryID)
        XCTAssertEqual(context.pasteboard.string(forType: .string), text)
        XCTAssertEqual(reloaded.entries.first?.copiedAt, Date(timeIntervalSince1970: 1_000))
    }

    func testClipboardHistoryLimitSettingTrimsAndPersists() {
        let fileContext: (directoryURL: URL, fileURL: URL)
        do {
            fileContext = try makeTemporaryFile(named: "clipboard.json")
        } catch {
            XCTFail("Failed to create temp file: \(error)")
            return
        }
        defer { try? FileManager.default.removeItem(at: fileContext.directoryURL) }
        let context = makeClipboardStore(fileURL: fileContext.fileURL)
        defer { context.defaults.removePersistentDomain(forName: context.suiteName) }
        let store = context.store

        for index in 0..<60 {
            store.ingest("clip \(index)", at: Date(timeIntervalSince1970: TimeInterval(index)))
        }
        XCTAssertEqual(store.entries.count, 60)

        store.setHistoryLimit(50)
        XCTAssertEqual(store.historyLimit, 50)
        XCTAssertEqual(store.entries.count, 50)
        XCTAssertFalse(store.entries.contains(where: { $0.text == "clip 0" }))
        XCTAssertTrue(store.entries.contains(where: { $0.text == "clip 59" }))
        store.flushPendingWrites()

        let reloaded = ClipboardHistoryStore(
            fileURL: fileContext.fileURL,
            userDefaults: context.defaults,
            pasteboard: context.pasteboard
        )
        XCTAssertEqual(reloaded.historyLimit, 50)
        XCTAssertEqual(reloaded.entries.count, 50)
    }

    func testClipboardCapturesImagesAndCopiesThemBack() throws {
        let fileContext = try makeTemporaryFile(named: "clipboard.json")
        defer { try? FileManager.default.removeItem(at: fileContext.directoryURL) }
        let context = makeClipboardStore(fileURL: fileContext.fileURL)
        defer { context.defaults.removePersistentDomain(forName: context.suiteName) }
        let store = context.store
        let png = try makePNG(width: 4, height: 3)

        context.pasteboard.clearContents()
        XCTAssertTrue(context.pasteboard.setData(png, forType: .png))
        store.capturePasteboardChangeIfNeeded()

        XCTAssertEqual(store.entries.count, 1)
        let entry = try XCTUnwrap(store.entries.first)
        XCTAssertEqual(entry.kind, .image)
        XCTAssertEqual(entry.imageWidth, 4)
        XCTAssertEqual(entry.imageHeight, 3)
        XCTAssertEqual(store.mediaEntryCount, 1)
        let imageURL = try XCTUnwrap(store.imageURL(for: entry))
        XCTAssertTrue(FileManager.default.fileExists(atPath: imageURL.path))

        context.pasteboard.clearContents()
        XCTAssertTrue(store.copyToPasteboard(id: entry.id))
        XCTAssertNotNil(context.pasteboard.data(forType: .png))

        // 同一张图片重复保存只刷新时间，不会多出一条。
        store.clearHistory()
        XCTAssertTrue(store.ingestImage(png, width: 4, height: 3, at: Date(timeIntervalSince1970: 2_000)))
        let directID = try XCTUnwrap(store.entries.first?.id)
        XCTAssertTrue(store.ingestImage(png, width: 4, height: 3, at: Date(timeIntervalSince1970: 2_100)))
        XCTAssertEqual(store.entries.count, 1)
        XCTAssertEqual(store.entries.first?.id, directID)

        // 关闭图片/文件保存后不再记录。
        store.setMediaCaptureEnabled(false)
        let other = try makePNG(width: 5, height: 3)
        XCTAssertFalse(store.ingestImage(other, width: 5, height: 3, at: Date(timeIntervalSince1970: 3_000)))
        context.pasteboard.clearContents()
        XCTAssertTrue(context.pasteboard.setData(other, forType: .png))
        store.capturePasteboardChangeIfNeeded()
        XCTAssertEqual(store.entries.count, 1)
    }

    func testClipboardCapturesFilesAndCopiesThemBack() throws {
        let fileContext = try makeTemporaryFile(named: "clipboard.json")
        defer { try? FileManager.default.removeItem(at: fileContext.directoryURL) }
        let context = makeClipboardStore(fileURL: fileContext.fileURL)
        defer { context.defaults.removePersistentDomain(forName: context.suiteName) }
        let store = context.store
        let sample = fileContext.directoryURL.appendingPathComponent("report.txt")
        try Data("hello".utf8).write(to: sample)

        context.pasteboard.clearContents()
        XCTAssertTrue(context.pasteboard.writeObjects([sample as NSURL]))
        store.capturePasteboardChangeIfNeeded()

        XCTAssertEqual(store.entries.count, 1)
        let entry = try XCTUnwrap(store.entries.first)
        XCTAssertEqual(entry.kind, .files)
        XCTAssertEqual(entry.filePaths, [sample.path])
        XCTAssertEqual(store.filteredEntries(query: "report").map(\.id), [entry.id])
        XCTAssertEqual(ClipClassifier.kind(of: entry), .files)

        context.pasteboard.clearContents()
        XCTAssertTrue(store.copyToPasteboard(id: entry.id))
        let urls = context.pasteboard.readObjects(
            forClasses: [NSURL.self],
            options: [.urlReadingFileURLsOnly: true]
        ) as? [NSURL]
        XCTAssertEqual(urls?.first?.path, sample.path)

        store.ingest("keep me", at: Date(timeIntervalSince1970: 1_000))
        store.clearMediaEntries()
        XCTAssertEqual(store.entries.map(\.text), ["keep me"])
    }

    func testClipboardMediaExpiresAndKeepsPinned() throws {
        let fileContext = try makeTemporaryFile(named: "clipboard.json")
        defer { try? FileManager.default.removeItem(at: fileContext.directoryURL) }
        let context = makeClipboardStore(fileURL: fileContext.fileURL)
        defer { context.defaults.removePersistentDomain(forName: context.suiteName) }
        let store = context.store
        let old = Date(timeIntervalSince1970: 1_000)
        let now = old.addingTimeInterval(3 * 86_400)
        let png1 = try makePNG(width: 4, height: 3)
        let png2 = try makePNG(width: 5, height: 3)

        XCTAssertTrue(store.ingestImage(png1, width: 4, height: 3, at: old))
        XCTAssertTrue(store.ingestImage(png2, width: 5, height: 3, at: now))
        store.ingest("old text", at: old)
        let expiredEntry = try XCTUnwrap(store.entries.first(where: { $0.imageWidth == 4 }))
        let expiredURL = try XCTUnwrap(store.imageURL(for: expiredEntry))
        let pinnedEntry = try XCTUnwrap(store.entries.first(where: { $0.imageWidth == 5 }))
        store.togglePin(id: pinnedEntry.id)

        // 8 天后：两条图片都超过 7 天，但固定的那条保留。
        store.pruneExpiredMedia(now: now.addingTimeInterval(8 * 86_400))
        XCTAssertNil(store.entries.first(where: { $0.id == expiredEntry.id }))
        XCTAssertNotNil(store.entries.first(where: { $0.id == pinnedEntry.id }))
        XCTAssertTrue(store.entries.contains(where: { $0.text == "old text" }))
        XCTAssertFalse(FileManager.default.fileExists(atPath: expiredURL.path))
        XCTAssertTrue(FileManager.default.fileExists(
            atPath: try XCTUnwrap(store.imageURL(for: pinnedEntry)).path
        ))

        // 新复制的未固定图片在清理时删除，固定图片和文字保留。
        let png3 = try makePNG(width: 6, height: 3)
        XCTAssertTrue(store.ingestImage(png3, width: 6, height: 3, at: now.addingTimeInterval(9 * 86_400)))
        XCTAssertEqual(store.mediaEntryCount, 2)
        XCTAssertEqual(store.unpinnedMediaEntryCount, 1)
        store.clearMediaEntries()
        XCTAssertEqual(store.mediaEntryCount, 1)
        XCTAssertNotNil(store.entries.first(where: { $0.id == pinnedEntry.id }))
        XCTAssertTrue(store.entries.contains(where: { $0.text == "old text" }))

        // 保留时间设为 0 表示不自动清理。
        store.setMediaRetentionDays(0)
        store.pruneExpiredMedia(now: now.addingTimeInterval(400 * 86_400))
        XCTAssertNotNil(store.entries.first(where: { $0.id == pinnedEntry.id }))
        XCTAssertEqual(context.defaults.integer(forKey: ClipboardHistoryStore.mediaRetentionDaysDefaultsKey), 0)
    }

    private func makeClipboardStore(fileURL: URL? = nil) -> (
        store: ClipboardHistoryStore,
        defaults: UserDefaults,
        suiteName: String,
        pasteboard: NSPasteboard
    ) {
        let suiteName = "CoolRun.PersonalToolsTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        let pasteboard = NSPasteboard(name: NSPasteboard.Name("\(suiteName).pasteboard"))
        return (
            ClipboardHistoryStore(fileURL: fileURL, userDefaults: defaults, pasteboard: pasteboard),
            defaults,
            suiteName,
            pasteboard
        )
    }

    private func makeTemporaryFile(named filename: String) throws -> (directoryURL: URL, fileURL: URL) {
        let directoryURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("CoolRun.PersonalToolsTests.\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)
        return (directoryURL, directoryURL.appendingPathComponent(filename))
    }

    private func makePNG(width: Int, height: Int) throws -> Data {
        let rep = try XCTUnwrap(NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: width,
            pixelsHigh: height,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        ))
        if let data = rep.bitmapData {
            for index in 0..<(rep.bytesPerRow * height) {
                data[index] = UInt8((index * 7) & 0xFF)
            }
        }
        return try XCTUnwrap(rep.representation(using: .png, properties: [:]))
    }
}

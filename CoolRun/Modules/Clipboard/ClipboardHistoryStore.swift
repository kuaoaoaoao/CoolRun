import AppKit
import CryptoKit
import Foundation
import Observation

enum ClipboardEntryKind: String, Codable, Sendable {
    case text
    case image
    case files
}

struct ClipboardHistoryEntry: Codable, Identifiable, Equatable, Sendable {
    let id: UUID
    var text: String
    var copiedAt: Date
    var isPinned: Bool
    var imageFileName: String? = nil
    var imageWidth: Int? = nil
    var imageHeight: Int? = nil
    var filePaths: [String]? = nil

    nonisolated var kind: ClipboardEntryKind {
        if let filePaths, !filePaths.isEmpty { return .files }
        if imageFileName != nil { return .image }
        return .text
    }

    nonisolated var dedupeKey: String {
        switch kind {
        case .files:
            return "files:" + (filePaths ?? []).sorted().joined(separator: "\n")
        case .image:
            return "image:" + (imageFileName ?? "")
        case .text:
            return "text:" + text
        }
    }
}

private struct ClipboardHistoryArchive: Codable {
    var version = 1
    var entries: [ClipboardHistoryEntry] = []
}

@MainActor
@Observable
final class ClipboardHistoryStore {
    static let shared = ClipboardHistoryStore(
        fileURL: GoldDataStorage.fileURL(named: "clipboard_history.json"),
        userDefaults: .standard,
        pasteboard: .general
    )

    nonisolated static let entryLimit = 200
    nonisolated static let historyLimitDefaultsKey = "clipboard_history_limit"
    nonisolated static let historyLimitOptions = [50, 100, 200, 500, 1000]
    nonisolated static let mediaCaptureDefaultsKey = "clipboard_media_capture_enabled"
    nonisolated static let mediaRetentionDaysDefaultsKey = "clipboard_media_retention_days"
    nonisolated static let defaultMediaRetentionDays = 7
    /// 0 表示不自动清理。
    nonisolated static let mediaRetentionOptions = [1, 7, 30, 90, 0]
    /// 单条最多留这么多字节。
    ///
    /// 剪贴板里偶尔会进来几 MB 的东西（整页 HTML、整段 JSON）。留着它们不只是占
    /// 磁盘：整个文件要重新编码落盘、分类要扫、SwiftUI 的 diff 也要比，每次复制
    /// 都会卡一下。64 KB 足够放下一屏代码或一篇短文。
    nonisolated static let textByteLimit = 64 * 1024
    /// 图片缩到最长边 1600 像素再存，够看清截图，又不至于把磁盘撑爆。
    nonisolated static let imageMaxPixelDimension = 1600
    nonisolated static let imageByteLimit = 8 * 1024 * 1024
    nonisolated static let monitoringDefaultsKey = "clipboard_history_monitoring_enabled"
    private static let ignoredPasteboardTypes = [
        NSPasteboard.PasteboardType("org.nspasteboard.ConcealedType"),
        NSPasteboard.PasteboardType("org.nspasteboard.TransientType"),
        NSPasteboard.PasteboardType("com.agilebits.onepassword"),
    ]
    nonisolated static func truncationMarker(lang: AppLanguage) -> String {
        "\n" + LocalizedString.l(
            lang,
            en: "… (the part over 64 KB was not saved)",
            zh: "…（超过 64 KB 的部分没有保存）",
            ja: "…（64 KB を超える部分は保存されていません）",
            ko: "… (64 KB를 넘는 부분은 저장되지 않았습니다)"
        )
    }

    private(set) var entries: [ClipboardHistoryEntry] = []
    /// 内容版本号。视图监听它而不是直接监听 `entries`：
    /// 比较两个十几 MB 的字符串数组本身就是开销。
    private(set) var revision: Int = 0
    private(set) var isMonitoringEnabled: Bool
    private(set) var historyLimit: Int
    private(set) var isMediaCaptureEnabled: Bool
    private(set) var mediaRetentionDays: Int

    var mediaEntryCount: Int {
        entries.reduce(0) { $0 + ($1.kind == .text ? 0 : 1) }
    }

    var unpinnedMediaEntryCount: Int {
        entries.reduce(0) { $0 + (($1.kind != .text && !$1.isPinned) ? 1 : 0) }
    }

    @ObservationIgnored private let fileURL: URL?
    @ObservationIgnored private let mediaDirectoryURL: URL?
    @ObservationIgnored private let userDefaults: UserDefaults
    @ObservationIgnored private let pasteboard: NSPasteboard
    @ObservationIgnored private var monitorTimer: Timer?
    @ObservationIgnored private var lastChangeCount: Int
    @ObservationIgnored private var lastPruneAt: Date

    init(fileURL: URL?, userDefaults: UserDefaults, pasteboard: NSPasteboard) {
        self.fileURL = fileURL
        self.mediaDirectoryURL = fileURL?
            .deletingLastPathComponent()
            .appendingPathComponent("clipboard_images", isDirectory: true)
        self.userDefaults = userDefaults
        self.pasteboard = pasteboard
        self.isMonitoringEnabled = userDefaults.object(forKey: Self.monitoringDefaultsKey) as? Bool ?? true
        self.historyLimit = Self.sanitizedLimit(userDefaults.object(forKey: Self.historyLimitDefaultsKey) as? Int ?? Self.entryLimit)
        self.isMediaCaptureEnabled = userDefaults.object(forKey: Self.mediaCaptureDefaultsKey) as? Bool ?? true
        self.mediaRetentionDays = Self.sanitizedRetentionDays(
            userDefaults.object(forKey: Self.mediaRetentionDaysDefaultsKey) as? Int ?? Self.defaultMediaRetentionDays
        )
        self.lastChangeCount = pasteboard.changeCount
        self.lastPruneAt = Date()
        load()
    }

    func startMonitoring() {
        pruneExpiredMedia()
        guard monitorTimer == nil else { return }
        // Do not import pasteboard content that predates this monitoring session.
        lastChangeCount = pasteboard.changeCount
        let timer = Timer.scheduledTimer(withTimeInterval: 0.8, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.capturePasteboardChangeIfNeeded()
            }
        }
        timer.tolerance = 0.2
        monitorTimer = timer
    }

    func stopMonitoring() {
        monitorTimer?.invalidate()
        monitorTimer = nil
    }

    func setMonitoringEnabled(_ enabled: Bool) {
        guard isMonitoringEnabled != enabled else { return }
        isMonitoringEnabled = enabled
        userDefaults.set(enabled, forKey: Self.monitoringDefaultsKey)
        // Skips any values copied while collection was paused.
        lastChangeCount = pasteboard.changeCount
    }

    func setHistoryLimit(_ limit: Int) {
        let safeLimit = Self.sanitizedLimit(limit)
        guard historyLimit != safeLimit else { return }
        historyLimit = safeLimit
        userDefaults.set(safeLimit, forKey: Self.historyLimitDefaultsKey)
        let before = entries
        entries = Self.retained(entries, limit: safeLimit)
        guard entries != before else { return }
        revision &+= 1
        removeOrphanedImageFiles()
        save()
    }

    func setMediaCaptureEnabled(_ enabled: Bool) {
        guard isMediaCaptureEnabled != enabled else { return }
        isMediaCaptureEnabled = enabled
        userDefaults.set(enabled, forKey: Self.mediaCaptureDefaultsKey)
    }

    func setMediaRetentionDays(_ days: Int) {
        let safeDays = Self.sanitizedRetentionDays(days)
        guard mediaRetentionDays != safeDays else { return }
        mediaRetentionDays = safeDays
        userDefaults.set(safeDays, forKey: Self.mediaRetentionDaysDefaultsKey)
        pruneExpiredMedia()
    }

    func filteredEntries(query: String) -> [ClipboardHistoryEntry] {
        let normalized = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalized.isEmpty else { return entries }
        return entries.filter { entry in
            if entry.text.localizedCaseInsensitiveContains(normalized) { return true }
            guard let paths = entry.filePaths else { return false }
            return paths.contains { $0.localizedCaseInsensitiveContains(normalized) }
        }
    }

    func imageURL(for entry: ClipboardHistoryEntry) -> URL? {
        guard let fileName = entry.imageFileName, let mediaDirectoryURL else { return nil }
        return mediaDirectoryURL.appendingPathComponent(fileName)
    }

    /// Writes an entry to the pasteboard without promoting it to the top of
    /// history, so in-app copies and quick-paste shortcuts keep a stable order.
    @discardableResult
    func copyToPasteboard(id: UUID) -> Bool {
        guard let entry = entries.first(where: { $0.id == id }) else { return false }
        pasteboard.clearContents()
        let didCopy: Bool
        switch entry.kind {
        case .text:
            didCopy = pasteboard.setString(entry.text, forType: .string)
        case .image:
            if let url = imageURL(for: entry), let data = try? Data(contentsOf: url) {
                didCopy = pasteboard.setData(data, forType: .png)
            } else {
                didCopy = false
            }
        case .files:
            let urls = (entry.filePaths ?? [])
                .filter { FileManager.default.fileExists(atPath: $0) }
                .map { NSURL(fileURLWithPath: $0) }
            didCopy = !urls.isEmpty && pasteboard.writeObjects(urls)
        }
        lastChangeCount = pasteboard.changeCount
        return didCopy
    }

    func togglePin(id: UUID) {
        guard let index = entries.firstIndex(where: { $0.id == id }) else { return }
        entries[index].isPinned.toggle()
        sortEntries()
        revision &+= 1
        save()
    }

    func deleteEntry(id: UUID) {
        let previousCount = entries.count
        entries.removeAll { $0.id == id }
        guard previousCount != entries.count else { return }
        revision &+= 1
        removeOrphanedImageFiles()
        save()
    }

    func clearHistory() {
        guard !entries.isEmpty else { return }
        entries = []
        revision &+= 1
        removeOrphanedImageFiles()
        save()
    }

    /// 清理已保存的图片/文件记录。默认保留已固定的条目。
    func clearMediaEntries(keepingPinned: Bool = true) {
        let before = entries.count
        entries.removeAll { entry in
            guard entry.kind != .text else { return false }
            return !(keepingPinned && entry.isPinned)
        }
        guard entries.count != before else { return }
        revision &+= 1
        removeOrphanedImageFiles()
        save()
    }

    /// 删除超过保留期限的未固定图片/文件记录。0 表示不自动清理。
    func pruneExpiredMedia(now: Date = Date()) {
        guard mediaRetentionDays > 0 else { return }
        let before = entries.count
        pruneExpiredMediaEntries(now: now)
        guard entries.count != before else { return }
        revision &+= 1
        removeOrphanedImageFiles()
        save()
    }

    /// Internal entry point used by pasteboard polling and deterministic tests.
    func ingest(_ text: String, at now: Date = Date()) {
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        let text = Self.clamped(text, lang: AppSettings.shared.language)
        let entry = ClipboardHistoryEntry(id: UUID(), text: text, copiedAt: now, isPinned: false)
        upsert(entry, at: now)
    }

    /// 记录复制到剪贴板的一组文件路径（只存路径，不复制文件内容）。
    @discardableResult
    func ingestFiles(_ paths: [String], at now: Date = Date()) -> Bool {
        guard isMediaCaptureEnabled else { return false }
        var uniquePaths: [String] = []
        for path in paths where !path.isEmpty && !uniquePaths.contains(path) {
            uniquePaths.append(path)
        }
        guard !uniquePaths.isEmpty else { return false }
        let names = uniquePaths.map { URL(fileURLWithPath: $0).lastPathComponent }
        let entry = ClipboardHistoryEntry(
            id: UUID(),
            text: names.joined(separator: ", "),
            copiedAt: now,
            isPinned: false,
            filePaths: uniquePaths
        )
        upsert(entry, at: now)
        return true
    }

    /// 保存一张图片（PNG 数据）到本机图片目录并记入历史。
    @discardableResult
    func ingestImage(_ pngData: Data, width: Int, height: Int, at now: Date = Date()) -> Bool {
        guard isMediaCaptureEnabled,
              let mediaDirectoryURL,
              !pngData.isEmpty,
              pngData.count <= Self.imageByteLimit else { return false }
        let hash = SHA256.hash(data: pngData).map { String(format: "%02x", $0) }.joined()
        let fileName = "\(hash).png"
        let url = mediaDirectoryURL.appendingPathComponent(fileName)
        do {
            try FileManager.default.createDirectory(at: mediaDirectoryURL, withIntermediateDirectories: true)
            if !FileManager.default.fileExists(atPath: url.path) {
                try pngData.write(to: url, options: .atomic)
            }
        } catch {
            return false
        }
        let entry = ClipboardHistoryEntry(
            id: UUID(),
            text: "Image \(width)×\(height)",
            copiedAt: now,
            isPinned: false,
            imageFileName: fileName,
            imageWidth: width,
            imageHeight: height
        )
        upsert(entry, at: now)
        return true
    }

    /// 超长文本按 UTF-8 字节截断，并留一句说明，避免"复制回去少了半截"的困惑。
    nonisolated static func clamped(_ text: String, lang: AppLanguage) -> String {
        let utf8 = text.utf8
        guard utf8.count > textByteLimit else { return text }
        let head = String(decoding: utf8.prefix(textByteLimit), as: UTF8.self)
        return head + truncationMarker(lang: lang)
    }

    nonisolated static func sanitizedLimit(_ value: Int) -> Int {
        min(max(value, 10), 2000)
    }

    nonisolated static func sanitizedRetentionDays(_ value: Int) -> Int {
        guard value >= 0 else { return defaultMediaRetentionDays }
        return min(value, 365)
    }

    nonisolated static func retained(
        _ source: [ClipboardHistoryEntry],
        limit: Int = entryLimit
    ) -> [ClipboardHistoryEntry] {
        let safeLimit = max(0, limit)
        var uniqueByKey: [String: ClipboardHistoryEntry] = [:]
        for entry in source.sorted(by: { $0.copiedAt < $1.copiedAt }) {
            let key = entry.dedupeKey
            if let existing = uniqueByKey[key] {
                uniqueByKey[key] = ClipboardHistoryEntry(
                    id: existing.id,
                    text: entry.text,
                    copiedAt: max(existing.copiedAt, entry.copiedAt),
                    isPinned: existing.isPinned || entry.isPinned,
                    imageFileName: entry.imageFileName ?? existing.imageFileName,
                    imageWidth: entry.imageWidth ?? existing.imageWidth,
                    imageHeight: entry.imageHeight ?? existing.imageHeight,
                    filePaths: entry.filePaths ?? existing.filePaths
                )
            } else {
                uniqueByKey[key] = entry
            }
        }

        var retained = uniqueByKey.values.sorted(by: Self.precedes)
        while retained.count > safeLimit {
            if let oldestUnpinned = retained.indices.reversed().first(where: { !retained[$0].isPinned }) {
                retained.remove(at: oldestUnpinned)
            } else {
                retained.removeLast()
            }
        }
        return retained
    }

    nonisolated private static func precedes(_ lhs: ClipboardHistoryEntry, _ rhs: ClipboardHistoryEntry) -> Bool {
        if lhs.isPinned != rhs.isPinned { return lhs.isPinned && !rhs.isPinned }
        return lhs.copiedAt > rhs.copiedAt
    }

    /// Checks the pasteboard once. Kept internal so pause/resume behavior can be
    /// verified deterministically without waiting for the monitoring timer.
    func capturePasteboardChangeIfNeeded() {
        // 定期清理过期媒体：即使很久没有新复制，旧图片/文件也会在一小时内被清掉。
        let now = Date()
        if now.timeIntervalSince(lastPruneAt) >= 3600 {
            lastPruneAt = now
            pruneExpiredMedia(now: now)
        }
        let currentChangeCount = pasteboard.changeCount
        guard currentChangeCount != lastChangeCount else { return }
        lastChangeCount = currentChangeCount
        guard isMonitoringEnabled,
              pasteboard.availableType(from: Self.ignoredPasteboardTypes) == nil else { return }
        capturePasteboardContents()
    }

    private func capturePasteboardContents() {
        if isMediaCaptureEnabled {
            if let paths = filePathsOnPasteboard() {
                ingestFiles(paths)
                return
            }
            if let image = imageOnPasteboard() {
                ingestImage(image.data, width: image.width, height: image.height)
                return
            }
        }
        if let text = pasteboard.string(forType: .string) {
            ingest(text)
        }
    }

    private func filePathsOnPasteboard() -> [String]? {
        let options: [NSPasteboard.ReadingOptionKey: Any] = [.urlReadingFileURLsOnly: true]
        guard let urls = pasteboard.readObjects(forClasses: [NSURL.self], options: options) as? [NSURL] else {
            return nil
        }
        let paths = urls.compactMap { $0.path }.filter { FileManager.default.fileExists(atPath: $0) }
        return paths.isEmpty ? nil : paths
    }

    private func imageOnPasteboard() -> (data: Data, width: Int, height: Int)? {
        let image: NSImage?
        if let data = pasteboard.data(forType: .png) ?? pasteboard.data(forType: .tiff) {
            image = NSImage(data: data)
        } else {
            image = NSImage(pasteboard: pasteboard)
        }
        guard let image else { return nil }
        return Self.pngData(from: image)
    }

    /// 把剪贴板里的图片缩到最长边 1600 像素并编码成 PNG。
    static func pngData(
        from image: NSImage,
        maxDimension: Int = imageMaxPixelDimension
    ) -> (data: Data, width: Int, height: Int)? {
        let pixelWidth: Int
        let pixelHeight: Int
        if let rep = image.representations.first, rep.pixelsWide > 0, rep.pixelsHigh > 0 {
            pixelWidth = rep.pixelsWide
            pixelHeight = rep.pixelsHigh
        } else {
            pixelWidth = Int(image.size.width.rounded())
            pixelHeight = Int(image.size.height.rounded())
        }
        guard pixelWidth > 0, pixelHeight > 0 else { return nil }

        let scale = min(1, CGFloat(maxDimension) / CGFloat(max(pixelWidth, pixelHeight)))
        let targetWidth = max(1, Int((CGFloat(pixelWidth) * scale).rounded()))
        let targetHeight = max(1, Int((CGFloat(pixelHeight) * scale).rounded()))

        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: targetWidth,
            pixelsHigh: targetHeight,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        ) else { return nil }
        rep.size = NSSize(width: targetWidth, height: targetHeight)

        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        image.draw(
            in: NSRect(x: 0, y: 0, width: targetWidth, height: targetHeight),
            from: .zero,
            operation: .copy,
            fraction: 1
        )
        NSGraphicsContext.restoreGraphicsState()

        guard let data = rep.representation(using: .png, properties: [:]) else { return nil }
        guard data.count <= imageByteLimit else { return nil }
        return (data, targetWidth, targetHeight)
    }

    private func upsert(_ entry: ClipboardHistoryEntry, at now: Date) {
        pruneExpiredMediaEntries(now: now)
        let key = entry.dedupeKey
        if let index = entries.firstIndex(where: { $0.dedupeKey == key }) {
            var existing = entries.remove(at: index)
            existing.copiedAt = now
            existing.text = entry.text
            existing.imageFileName = entry.imageFileName ?? existing.imageFileName
            existing.imageWidth = entry.imageWidth ?? existing.imageWidth
            existing.imageHeight = entry.imageHeight ?? existing.imageHeight
            existing.filePaths = entry.filePaths ?? existing.filePaths
            entries.append(existing)
        } else {
            entries.append(entry)
        }
        entries = Self.retained(entries, limit: historyLimit)
        revision &+= 1
        removeOrphanedImageFiles()
        save()
    }

    private func pruneExpiredMediaEntries(now: Date) {
        guard mediaRetentionDays > 0 else { return }
        let cutoff = now.addingTimeInterval(-TimeInterval(mediaRetentionDays) * 86_400)
        entries.removeAll { $0.kind != .text && !$0.isPinned && $0.copiedAt < cutoff }
    }

    private func removeOrphanedImageFiles() {
        guard let mediaDirectoryURL,
              let files = try? FileManager.default.contentsOfDirectory(
                at: mediaDirectoryURL,
                includingPropertiesForKeys: nil,
                options: [.skipsHiddenFiles]
              ) else { return }
        let live = Set(entries.compactMap(\.imageFileName))
        for file in files where !live.contains(file.lastPathComponent) {
            try? FileManager.default.removeItem(at: file)
        }
    }

    private func sortEntries() {
        entries.sort(by: Self.precedes)
    }

    private func load() {
        guard let fileURL, let data = try? Data(contentsOf: fileURL) else { return }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        guard let archive = try? decoder.decode(ClipboardHistoryArchive.self, from: data) else { return }
        let loaded = Self.retained(archive.entries, limit: historyLimit)

        // 一次性瘦身：早期版本把几 MB 的条目原样存了下来，文件涨到十几 MB，
        // 每次落盘和 diff 都跟着变慢。这里把历史里的超长条目截断，
        // 截断后写回一次，之后就不会再触发。
        var changed = false
        var migrated = loaded.map { entry -> ClipboardHistoryEntry in
            let clamped = Self.clamped(entry.text, lang: AppSettings.shared.language)
            guard clamped != entry.text else { return entry }
            changed = true
            var updated = entry
            updated.text = clamped
            return updated
        }
        if mediaRetentionDays > 0 {
            let cutoff = Date().addingTimeInterval(-TimeInterval(mediaRetentionDays) * 86_400)
            let before = migrated.count
            migrated.removeAll { $0.kind != .text && !$0.isPinned && $0.copiedAt < cutoff }
            if migrated.count != before { changed = true }
        }
        entries = migrated
        removeOrphanedImageFiles()
        if changed { save() }
    }

    private func save() {
        guard let fileURL else { return }
        // 编码留在主线程（截断之后一次只要几毫秒），真正的写盘挪到后台队列：
        // 原子写十几 MB 不该发生在复制动作的同一帧里。串行队列保证先后顺序，
        // 后写的快照覆盖先写的。
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]
        guard let data = try? encoder.encode(ClipboardHistoryArchive(entries: entries)) else { return }
        Self.saveQueue.async {
            try? data.write(to: fileURL, options: .atomic)
        }
    }

    /// 等挂起的落盘跑完。测试和 App 退出前用——落盘在后台队列上，
    /// 进程直接退出会丢掉最后一次写。
    nonisolated func flushPendingWrites() {
        Self.saveQueue.sync {}
    }

    private nonisolated static let saveQueue = DispatchQueue(label: "coolrun.clipboard.save", qos: .utility)
}

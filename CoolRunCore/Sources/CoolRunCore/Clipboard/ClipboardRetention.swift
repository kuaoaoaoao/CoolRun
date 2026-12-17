import Foundation

/// 剪切板规则常量。各端必须保持一致。
public enum ClipboardLimits {
    public static let entryLimit = 200
    public static let historyLimitOptions = [50, 100, 200, 500, 1000]
    public static let defaultMediaRetentionDays = 7
    /// 0 表示不自动清理。
    public static let mediaRetentionOptions = [1, 7, 30, 90, 0]
    public static let textByteLimit = 64 * 1024
    public static let imageMaxPixelDimension = 1600
    public static let imageByteLimit = 8 * 1024 * 1024

    public static func sanitizedLimit(_ value: Int) -> Int {
        min(max(value, 10), 2000)
    }

    public static func sanitizedRetentionDays(_ value: Int) -> Int {
        guard value >= 0 else { return defaultMediaRetentionDays }
        return min(value, 365)
    }

    public static func clampedText(_ text: String, marker: String) -> String {
        let utf8 = text.utf8
        guard utf8.count > textByteLimit else { return text }
        let head = String(decoding: utf8.prefix(textByteLimit), as: UTF8.self)
        return head + marker
    }
}

/// 去重、固定优先、按条数裁剪、媒体过期规则。
public enum ClipboardRetention {
    public static func retained(
        _ source: [ClipboardHistoryEntry],
        limit: Int = ClipboardLimits.entryLimit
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

        var retained = uniqueByKey.values.sorted(by: precedes)
        while retained.count > safeLimit {
            if let oldestUnpinned = retained.indices.reversed().first(where: { !retained[$0].isPinned }) {
                retained.remove(at: oldestUnpinned)
            } else {
                retained.removeLast()
            }
        }
        return retained
    }

    public static func precedes(_ lhs: ClipboardHistoryEntry, _ rhs: ClipboardHistoryEntry) -> Bool {
        if lhs.isPinned != rhs.isPinned { return lhs.isPinned && !rhs.isPinned }
        return lhs.copiedAt > rhs.copiedAt
    }

    public static func isExpired(
        _ entry: ClipboardHistoryEntry,
        retentionDays: Int,
        now: Date
    ) -> Bool {
        guard retentionDays > 0, entry.kind != .text, !entry.isPinned else { return false }
        let cutoff = now.addingTimeInterval(-TimeInterval(retentionDays) * 86_400)
        return entry.copiedAt < cutoff
    }
}

import Foundation

/// iPhone ↔ Apple Watch 之间同步的精简快照。
/// 只包含手表端首期需要展示的数据，避免把大体积历史和媒体传到手表。
public struct WatchSnapshot: Codable, Sendable {
    public var generatedAt: Date
    public var goldQuote: GoldPriceQuote?
    public var goldRecords: [GoldPriceRecord]
    public var countdowns: [CountdownEvent]
    public var birthdays: [Birthday]
    public var notes: [NoteRecord]
    public var englishProgress: EnglishProgressData?

    public init(
        generatedAt: Date = Date(),
        goldQuote: GoldPriceQuote? = nil,
        goldRecords: [GoldPriceRecord] = [],
        countdowns: [CountdownEvent] = [],
        birthdays: [Birthday] = [],
        notes: [NoteRecord] = [],
        englishProgress: EnglishProgressData? = nil
    ) {
        self.generatedAt = generatedAt
        self.goldQuote = goldQuote
        self.goldRecords = goldRecords
        self.countdowns = countdowns
        self.birthdays = birthdays
        self.notes = notes
        self.englishProgress = englishProgress
    }

    /// 合并来自 iPhone 的快照：以 iPhone 为权威来源，同时保留手表端尚在快照生成后创建/修改的本地笔记与更新的金价。
    public mutating func mergeIncoming(_ incoming: WatchSnapshot, maxRecords: Int = 200) {
        let localQuote = goldQuote
        let localNotes = notes

        generatedAt = incoming.generatedAt
        if let localQuote,
           localQuote.updatedAt > (incoming.goldQuote?.updatedAt ?? .distantPast) {
            goldQuote = localQuote
            let existingIDs = Set(incoming.goldRecords.map(\.id))
            let newerLocal = goldRecords.filter {
                !existingIDs.contains($0.id) && $0.timestamp > incoming.generatedAt
            }
            goldRecords = (incoming.goldRecords + newerLocal)
                .sorted { $0.timestamp < $1.timestamp }
            if goldRecords.count > maxRecords {
                goldRecords.removeFirst(goldRecords.count - maxRecords)
            }
        } else {
            goldQuote = incoming.goldQuote
            goldRecords = incoming.goldRecords
        }

        countdowns = incoming.countdowns
        birthdays = incoming.birthdays
        englishProgress = incoming.englishProgress

        var mergedNotes = Dictionary(uniqueKeysWithValues: incoming.notes.map { ($0.id, $0) })
        for localNote in localNotes {
            if let remoteNote = mergedNotes[localNote.id] {
                if localNote.updatedAt > remoteNote.updatedAt {
                    mergedNotes[localNote.id] = localNote
                }
            } else if localNote.updatedAt > incoming.generatedAt {
                mergedNotes[localNote.id] = localNote
            }
        }
        notes = mergedNotes.values.sorted {
            if $0.isPinned != $1.isPinned { return $0.isPinned && !$1.isPinned }
            return $0.updatedAt > $1.updatedAt
        }
    }
}

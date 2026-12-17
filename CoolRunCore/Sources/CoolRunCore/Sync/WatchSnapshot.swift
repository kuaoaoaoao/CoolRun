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
}

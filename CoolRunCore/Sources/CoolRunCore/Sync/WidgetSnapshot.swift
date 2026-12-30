import Foundation

/// iOS 主 App 与 Widget 共享的精简摘要。
public struct WidgetSnapshot: Codable, Sendable {
    public var goldPrice: Double?
    public var goldChange: Double?
    public var goldRate: Double?
    public var goldUpdatedAt: Date?
    public var countdownName: String?
    public var countdownDays: Int?
    public var englishLearned: Int
    public var englishTarget: Int
    public var notesCount: Int
    public var updatedAt: Date

    public init(
        goldPrice: Double? = nil,
        goldChange: Double? = nil,
        goldRate: Double? = nil,
        goldUpdatedAt: Date? = nil,
        countdownName: String? = nil,
        countdownDays: Int? = nil,
        englishLearned: Int = 0,
        englishTarget: Int = 10,
        notesCount: Int = 0,
        updatedAt: Date = Date()
    ) {
        self.goldPrice = goldPrice
        self.goldChange = goldChange
        self.goldRate = goldRate
        self.goldUpdatedAt = goldUpdatedAt
        self.countdownName = countdownName
        self.countdownDays = countdownDays
        self.englishLearned = englishLearned
        self.englishTarget = englishTarget
        self.notesCount = notesCount
        self.updatedAt = updatedAt
    }

    public static func make(
        goldQuote: GoldPriceQuote?,
        lastRecord: GoldPriceRecord?,
        nextCountdown: (event: CountdownEvent, date: Date, days: Int)?,
        english: EnglishDailySummary,
        notesCount: Int,
        updatedAt: Date = Date()
    ) -> WidgetSnapshot {
        WidgetSnapshot(
            goldPrice: goldQuote?.cnyPerGram ?? lastRecord?.price,
            goldChange: goldQuote?.changeAmount,
            goldRate: goldQuote?.changeRatePercent,
            goldUpdatedAt: goldQuote?.updatedAt ?? lastRecord?.timestamp,
            countdownName: nextCountdown?.event.name,
            countdownDays: nextCountdown?.days,
            englishLearned: english.learnedCount,
            englishTarget: english.dailyTarget,
            notesCount: notesCount,
            updatedAt: updatedAt
        )
    }
}

/// App Group 共享存储。Widget 扩展与主 App 都通过它读写最新快照。
public enum WidgetSharedStore {
    public static let appGroup = "group.kuao.CoolRun"
    private static let key = "coolrun_widget_snapshot"

    public static func save(_ snapshot: WidgetSnapshot) {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(snapshot) else { return }
        UserDefaults(suiteName: appGroup)?.set(data, forKey: key)
    }

    public static func load() -> WidgetSnapshot? {
        guard let data = UserDefaults(suiteName: appGroup)?.data(forKey: key) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(WidgetSnapshot.self, from: data)
    }
}

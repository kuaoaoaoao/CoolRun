import Foundation

// MARK: - Data Models

public struct DataArchive: Codable, Sendable {
    public let version: Int
    public let exportedAt: Date
    public let appVersion: String
    public let birthdays: [Birthday]
    // v2 追加：倒数日（可选以兼容 v1 档案）
    public let countdownEvents: [CountdownEvent]?
    public let englishProgress: EnglishProgressData?
    public let goldPriceRecords: [GoldPriceRecord]
    public let goldPredictionLearningRecords: [GoldPredictionLearningRecord]
    // v1.1 追加：交易流水（可选，兼容旧档案 decodeIfPresent）
    public let goldTrades: [GoldTradeRecord]?
    public let appSettings: SettingsData?
    // v3 追加：一周预测记录（可选，兼容旧档案）
    public let goldWeeklyForecastRecords: [GoldWeeklyForecastRecord]?
    public var notesArchive: NotesArchive?

    public init(
        version: Int,
        exportedAt: Date,
        appVersion: String,
        birthdays: [Birthday],
        countdownEvents: [CountdownEvent]?,
        englishProgress: EnglishProgressData?,
        goldPriceRecords: [GoldPriceRecord],
        goldPredictionLearningRecords: [GoldPredictionLearningRecord],
        goldTrades: [GoldTradeRecord]?,
        appSettings: SettingsData?,
        goldWeeklyForecastRecords: [GoldWeeklyForecastRecord]?,
        notesArchive: NotesArchive? = nil
    ) {
        self.version = version
        self.exportedAt = exportedAt
        self.appVersion = appVersion
        self.birthdays = birthdays
        self.countdownEvents = countdownEvents
        self.englishProgress = englishProgress
        self.goldPriceRecords = goldPriceRecords
        self.goldPredictionLearningRecords = goldPredictionLearningRecords
        self.goldTrades = goldTrades
        self.appSettings = appSettings
        self.goldWeeklyForecastRecords = goldWeeklyForecastRecords
        self.notesArchive = notesArchive
    }
}

// Extension to make GoldPredictionLearningRecord conform to Codable if needed
// It already conforms to Codable, so no changes needed.

public struct EnglishProgressData: Codable, Sendable {
    public let records: [String: EnglishItemProgress]
    public let activityDays: Set<String>
    public let learnedItemIDsByDay: [String: Set<String>]

    public init(
        records: [String: EnglishItemProgress],
        activityDays: Set<String>,
        learnedItemIDsByDay: [String: Set<String>]
    ) {
        self.records = records
        self.activityDays = activityDays
        self.learnedItemIDsByDay = learnedItemIDsByDay
    }
}

public struct SettingsData: Codable, Sendable {
    public let language: String
    public let menuBarDisplayMode: String
    public let systemRefreshRate: String
    public let goldRefreshRate: String
    public let menuBarAnimationRate: String
    public let englishAccent: String
    public let englishStage: String
    public let englishTTSBackend: String
    public let englishNormalRate: Double
    public let englishSlowRate: Double
    public let englishVolume: Double
    public let englishRepeatCount: Int
    public let englishItemInterval: Double
    public let englishDailyTarget: Int
    public let englishShowTranslation: Bool
    public let englishSpeakTranslation: Bool
    // v2 追加字段均为可选，旧备份可继续解码。
    public let goldHoldingGramsText: String?
    public let goldHoldingAverageCostText: String?
    // v4 追加：面板模块显隐配置（可选，兼容旧档案）
    public let visibleTabs: [String]?
    public var appearance: String? = nil
    public var monitorLayout: String? = nil

    public init(
        language: String,
        menuBarDisplayMode: String,
        systemRefreshRate: String,
        goldRefreshRate: String,
        menuBarAnimationRate: String,
        englishAccent: String,
        englishStage: String,
        englishTTSBackend: String,
        englishNormalRate: Double,
        englishSlowRate: Double,
        englishVolume: Double,
        englishRepeatCount: Int,
        englishItemInterval: Double,
        englishDailyTarget: Int,
        englishShowTranslation: Bool,
        englishSpeakTranslation: Bool,
        goldHoldingGramsText: String?,
        goldHoldingAverageCostText: String?,
        visibleTabs: [String]?,
        appearance: String? = nil,
        monitorLayout: String? = nil
    ) {
        self.language = language
        self.menuBarDisplayMode = menuBarDisplayMode
        self.systemRefreshRate = systemRefreshRate
        self.goldRefreshRate = goldRefreshRate
        self.menuBarAnimationRate = menuBarAnimationRate
        self.englishAccent = englishAccent
        self.englishStage = englishStage
        self.englishTTSBackend = englishTTSBackend
        self.englishNormalRate = englishNormalRate
        self.englishSlowRate = englishSlowRate
        self.englishVolume = englishVolume
        self.englishRepeatCount = englishRepeatCount
        self.englishItemInterval = englishItemInterval
        self.englishDailyTarget = englishDailyTarget
        self.englishShowTranslation = englishShowTranslation
        self.englishSpeakTranslation = englishSpeakTranslation
        self.goldHoldingGramsText = goldHoldingGramsText
        self.goldHoldingAverageCostText = goldHoldingAverageCostText
        self.visibleTabs = visibleTabs
        self.appearance = appearance
        self.monitorLayout = monitorLayout
    }
}


import Foundation

public enum SpeechState: Equatable {
    case idle
    case playing
    case paused
}

public enum EnglishLearningCategory: String, CaseIterable, Codable, Identifiable, Sendable {
    case words
    case sentences
    case passages
    case daily

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .words: return LocalizedString.english("words")
        case .sentences: return LocalizedString.english("sentences")
        case .passages: return LocalizedString.english("passages")
        case .daily: return LocalizedString.english("daily")
        }
    }

    public var icon: String {
        switch self {
        case .words: return "character.book.closed"
        case .sentences: return "text.bubble"
        case .passages: return "doc.text"
        case .daily: return "sun.max.fill"
        }
    }
}

public enum EnglishDifficulty: String, CaseIterable, Codable, Identifiable, Sendable {
    case beginner
    case elementary
    case intermediate

    public var id: String { rawValue }
}

public enum EnglishAccent: String, CaseIterable, Codable, Identifiable, Sendable {
    case american = "en-US"
    case british = "en-GB"

    public var id: String { rawValue }
    public var title: String { self == .american ? LocalizedString.english("american") : LocalizedString.english("british") }
    public var shortTitle: String { self == .american ? LocalizedString.english("american_short") : LocalizedString.english("british_short") }
}

public enum EnglishStage: String, CaseIterable, Codable, Identifiable, Sendable {
    case daily
    case primarySchool = "primary_school"
    case middleSchool = "middle_school"
    case highSchool = "high_school"
    case cet4
    case cet6
    case ielts
    case toefl

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .daily: return LocalizedString.english("stage_daily")
        case .primarySchool: return LocalizedString.english("stage_primary")
        case .middleSchool: return LocalizedString.english("stage_middle")
        case .highSchool: return LocalizedString.english("stage_high")
        case .cet4: return LocalizedString.english("stage_cet4")
        case .cet6: return LocalizedString.english("stage_cet6")
        case .ielts: return LocalizedString.english("stage_ielts")
        case .toefl: return LocalizedString.english("stage_toefl")
        }
    }

    public var shortTitle: String {
        switch self {
        case .daily: return LocalizedString.english("stage_daily_short")
        case .primarySchool: return LocalizedString.english("stage_primary_short")
        case .middleSchool: return LocalizedString.english("stage_middle_short")
        case .highSchool: return LocalizedString.english("stage_high_short")
        case .cet4: return LocalizedString.english("stage_cet4_short")
        case .cet6: return LocalizedString.english("stage_cet6_short")
        case .ielts: return LocalizedString.english("stage_ielts_short")
        case .toefl: return LocalizedString.english("stage_toefl_short")
        }
    }

    public var icon: String {
        switch self {
        case .daily: return "sun.max"
        case .primarySchool: return "backpack"
        case .middleSchool: return "graduationcap"
        case .highSchool: return "book.closed"
        case .cet4: return "medal"
        case .cet6: return "rosette"
        case .ielts: return "globe.europe.africa"
        case .toefl: return "airplane"
        }
    }

    public var summary: String {
        switch self {
        case .daily: return LocalizedString.english("stage_daily_desc")
        case .primarySchool: return LocalizedString.english("stage_primary_desc")
        case .middleSchool: return LocalizedString.english("stage_middle_desc")
        case .highSchool: return LocalizedString.english("stage_high_desc")
        case .cet4: return LocalizedString.english("stage_cet4_desc")
        case .cet6: return LocalizedString.english("stage_cet6_desc")
        case .ielts: return LocalizedString.english("stage_ielts_desc")
        case .toefl: return LocalizedString.english("stage_toefl_desc")
        }
    }
}

public enum EnglishMenuTextStyle: String, CaseIterable, Codable, Identifiable, Sendable {
    case englishOnly
    case englishAndChinese

    public var id: String { rawValue }
    public var title: String { self == .englishOnly ? LocalizedString.english("english_only") : LocalizedString.english("english_and_chinese") }
}

public enum EnglishTTSBackend: String, CaseIterable, Codable, Identifiable, Sendable {
    case system
    case kokoro

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .system: return LocalizedString.english("system_voice")
        case .kokoro: return LocalizedString.english("kokoro_experimental")
        }
    }
}

public enum EnglishMasteryLevel: Int, CaseIterable, Codable, Comparable, Sendable {
    case new = 0
    case unfamiliar = 1
    case learning = 2
    case familiar = 3
    case mastered = 4

    public static func < (lhs: EnglishMasteryLevel, rhs: EnglishMasteryLevel) -> Bool {
        lhs.rawValue < rhs.rawValue
    }

    public var title: String {
        switch self {
        case .new: return LocalizedString.english("mastery_new")
        case .unfamiliar: return LocalizedString.english("mastery_unfamiliar")
        case .learning: return LocalizedString.english("mastery_learning")
        case .familiar: return LocalizedString.english("mastery_familiar")
        case .mastered: return LocalizedString.english("mastery_mastered")
        }
    }

    public var nextReviewDays: Int {
        switch self {
        case .new, .unfamiliar: return 1
        case .learning: return 3
        case .familiar: return 7
        case .mastered: return 30
        }
    }
}

public struct EnglishLearningItem: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public let category: EnglishLearningCategory
    public let difficulty: EnglishDifficulty
    public let stage: EnglishStage
    public let title: String
    public let pronunciation: String?
    public let partOfSpeech: String?
    public let translation: String
    public let example: String?
    public let exampleTranslation: String?
    public let source: String?
    public let passageSentences: [String]

    public init(
        id: String,
        category: EnglishLearningCategory,
        difficulty: EnglishDifficulty = .beginner,
        stage: EnglishStage = .daily,
        title: String,
        pronunciation: String? = nil,
        partOfSpeech: String? = nil,
        translation: String,
        example: String? = nil,
        exampleTranslation: String? = nil,
        source: String? = nil,
        passageSentences: [String] = []
    ) {
        self.id = id
        self.category = category
        self.difficulty = difficulty
        self.stage = stage
        self.title = title
        self.pronunciation = pronunciation
        self.partOfSpeech = partOfSpeech
        self.translation = translation
        self.example = example
        self.exampleTranslation = exampleTranslation
        self.source = source
        self.passageSentences = passageSentences
    }

    public var speechSegments: [String] {
        passageSentences.isEmpty ? [title] : passageSentences
    }

    public func menuBarText(style: EnglishMenuTextStyle, activeSegment: String? = nil, limit: Int = 26) -> String {
        let english = activeSegment?.isEmpty == false ? activeSegment! : title
        let combined: String
        if style == .englishAndChinese, category == .words {
            combined = "\(english) · \(translation)"
        } else {
            combined = english
        }
        return Self.compact(combined, limit: limit)
    }

    public static func compact(_ text: String, limit: Int) -> String {
        let normalized = text.replacingOccurrences(of: "\n", with: " ")
            .replacingOccurrences(of: "  ", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard limit > 1, normalized.count > limit else { return normalized }
        return String(normalized.prefix(limit - 1)).trimmingCharacters(in: .whitespaces) + "…"
    }
}

public struct EnglishItemProgress: Codable, Equatable, Sendable {
    public var viewCount = 0
    public var listenCount = 0
    public var mastery = EnglishMasteryLevel.new
    public var isFavorite = false
    public var lastStudiedAt: Date?
    public var nextReviewAt: Date?

    public init(
        viewCount: Int = 0,
        listenCount: Int = 0,
        mastery: EnglishMasteryLevel = .new,
        isFavorite: Bool = false,
        lastStudiedAt: Date? = nil,
        nextReviewAt: Date? = nil
    ) {
        self.viewCount = viewCount
        self.listenCount = listenCount
        self.mastery = mastery
        self.isFavorite = isFavorite
        self.lastStudiedAt = lastStudiedAt
        self.nextReviewAt = nextReviewAt
    }
}

public struct EnglishDailySummary: Equatable, Sendable {
    public let learnedCount: Int
    public let dailyTarget: Int
    public let masteredCount: Int
    public let streak: Int

    public init(learnedCount: Int, dailyTarget: Int, masteredCount: Int, streak: Int) {
        self.learnedCount = learnedCount
        self.dailyTarget = dailyTarget
        self.masteredCount = masteredCount
        self.streak = streak
    }

    public var progress: Double {
        guard dailyTarget > 0 else { return 1 }
        return min(Double(learnedCount) / Double(dailyTarget), 1)
    }

    public var isGoalComplete: Bool { learnedCount >= dailyTarget }
}

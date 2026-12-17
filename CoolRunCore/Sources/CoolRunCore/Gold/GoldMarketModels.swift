import Foundation

public struct GoldRemotePricePoint: Equatable, Sendable {
    public let price: Double
    public let timestamp: Date

    public init(price: Double, timestamp: Date) {
        self.price = price
        self.timestamp = timestamp
    }
}

public enum GoldHistoryRange: String, CaseIterable, Sendable {
    case week = "w"
    case month = "m"
    case quarter = "q"
    case halfYear = "h"
    case year = "y"
}

/// 走势图展示范围：今日取官方分时，其余取历史日线
public enum GoldChartRange: String, CaseIterable, Sendable {
    case today
    case week
    case month
    case quarter
    case halfYear
    case year

    // 金融通用缩写，无需本地化
    public var shortLabel: String {
        switch self {
        case .today: "1D"
        case .week: "1W"
        case .month: "1M"
        case .quarter: "3M"
        case .halfYear: "6M"
        case .year: "1Y"
        }
    }

    public var historyRange: GoldHistoryRange? {
        switch self {
        case .today: nil
        case .week: .week
        case .month: .month
        case .quarter: .quarter
        case .halfYear: .halfYear
        case .year: .year
        }
    }
}

public struct GoldMultiSourcePrice: Identifiable, Equatable, Sendable {
    public let id = UUID()
    public let name: String
    public let price: Double
    public let change: Double?
    public let changeRatePercent: Double?
    public let updatedAt: Date?

    public init(
        name: String,
        price: Double,
        change: Double?,
        changeRatePercent: Double?,
        updatedAt: Date?
    ) {
        self.name = name
        self.price = price
        self.change = change
        self.changeRatePercent = changeRatePercent
        self.updatedAt = updatedAt
    }
}

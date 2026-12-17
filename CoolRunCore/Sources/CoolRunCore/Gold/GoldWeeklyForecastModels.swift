import Foundation

// MARK: - 方向与信心

/// 一周方向三分类。实际收益率 > 0.5% 为 up，-0.5%...0.5% 为 flat，< -0.5% 为 down。
public enum GoldWeeklyForecastDirection: String, Codable, Sendable, Equatable {
    case up, flat, down

    public static func classify(actualReturn: Double) -> Self {
        if actualReturn > GoldWeeklyForecastPolicy.flatReturnThreshold { return .up }
        if actualReturn < -GoldWeeklyForecastPolicy.flatReturnThreshold { return .down }
        return .flat
    }
}

/// 信心等级不是上涨概率；只表达数据、来源与回测对结论的支持程度。
public enum GoldWeeklyForecastConfidence: String, Codable, Sendable, Equatable, Comparable {
    case unavailable, low, medium, high
}

extension GoldWeeklyForecastConfidence {
    public static func < (lhs: Self, rhs: Self) -> Bool {
        let order: [Self] = [.unavailable, .low, .medium, .high]
        return order.firstIndex(of: lhs)! < order.firstIndex(of: rhs)!
    }

    public var upgraded: Self {
        switch self {
        case .unavailable: .low
        case .low: .medium
        case .medium, .high: .high
        }
    }

    public var downgraded: Self {
        switch self {
        case .high: .medium
        case .medium: .low
        case .low, .unavailable: .unavailable
        }
    }
}

// MARK: - 状态与来源兼容性

/// 只有 ready 可以携带 forecast；其余状态必须说明原因并停止发布方向。
public enum GoldWeeklyForecastStatus: String, Codable, Sendable, Equatable {
    case ready
    case insufficientHistory
    case staleData
    case sourceMismatch
    case validationFailed
    case sourceUnavailable
}

public enum GoldForecastSourceCompatibility: String, Codable, Sendable, Equatable {
    case verified, proxy, incompatible
}

// MARK: - 固定策略参数

public enum GoldWeeklyForecastPolicy {
    public static let modelVersion = "gold-weekly-2026.08.30.1"
    public static let flatReturnThreshold = 0.005
    public static let scoreDirectionThreshold = 0.18
    public static let minimumDailyCloses = 120
    public static let normalDailyCloses = 180
    public static let highDailyCloses = 240
    public static let horizonDays = 7
    public static let validationGraceDays = 3
    public static let maximumLatestAge: TimeInterval = 96 * 60 * 60
    public static let simulationCount = 2_000
}

// MARK: - 数据点与分量

/// 上海日历归并后的有效日收盘。
public struct GoldDailyClose: Codable, Sendable, Equatable {
    public let date: Date
    public let close: Double

    public init(date: Date, close: Double) {
        self.date = date
        self.close = close
    }
}

public struct GoldWeeklyForecastComponents: Codable, Sendable, Equatable {
    public let trend: Double
    public let momentum: Double
    public let meanReversion: Double
    public let bootstrap: Double
    public let composite: Double

    public init(trend: Double, momentum: Double, meanReversion: Double, bootstrap: Double, composite: Double) {
        self.trend = trend
        self.momentum = momentum
        self.meanReversion = meanReversion
        self.bootstrap = bootstrap
        self.composite = composite
    }
}

// MARK: - 回测摘要

public struct GoldWeeklyForecastBacktestSummary: Codable, Sendable, Equatable {
    public let resolvedCount: Int
    public let classCounts: [GoldWeeklyForecastDirection: Int]
    public let overallAccuracy: Double?
    public let balancedAccuracy: Double?
    public let majorityBaselineAccuracy: Double?
    public let meanAbsoluteReturnError: Double?
    public let confusionMatrix: [GoldWeeklyForecastDirection: [GoldWeeklyForecastDirection: Int]]
    public let passedReleaseGate: Bool
    public let failureReasons: [String]

    public init(
        resolvedCount: Int,
        classCounts: [GoldWeeklyForecastDirection: Int],
        overallAccuracy: Double?,
        balancedAccuracy: Double?,
        majorityBaselineAccuracy: Double?,
        meanAbsoluteReturnError: Double?,
        confusionMatrix: [GoldWeeklyForecastDirection: [GoldWeeklyForecastDirection: Int]],
        passedReleaseGate: Bool,
        failureReasons: [String]
    ) {
        self.resolvedCount = resolvedCount
        self.classCounts = classCounts
        self.overallAccuracy = overallAccuracy
        self.balancedAccuracy = balancedAccuracy
        self.majorityBaselineAccuracy = majorityBaselineAccuracy
        self.meanAbsoluteReturnError = meanAbsoluteReturnError
        self.confusionMatrix = confusionMatrix
        self.passedReleaseGate = passedReleaseGate
        self.failureReasons = failureReasons
    }
}

// MARK: - 预测

public struct GoldWeeklyForecast: Codable, Sendable, Equatable {
    public let direction: GoldWeeklyForecastDirection
    public let confidence: GoldWeeklyForecastConfidence
    public let startPrice: Double
    public let expectedPrice: Double
    public let expectedReturn: Double
    public let p10: Double
    public let p50: Double
    public let p90: Double
    public let generatedAt: Date
    public let targetDate: Date
    public let dataUpdatedAt: Date
    public let currentPriceSource: String
    public let historySource: String
    public let sourceCompatibility: GoldForecastSourceCompatibility
    public let components: GoldWeeklyForecastComponents
    public let reasons: [String]
    public let counterRisks: [String]
    public let modelVersion: String

    public init(
        direction: GoldWeeklyForecastDirection,
        confidence: GoldWeeklyForecastConfidence,
        startPrice: Double,
        expectedPrice: Double,
        expectedReturn: Double,
        p10: Double,
        p50: Double,
        p90: Double,
        generatedAt: Date,
        targetDate: Date,
        dataUpdatedAt: Date,
        currentPriceSource: String,
        historySource: String,
        sourceCompatibility: GoldForecastSourceCompatibility,
        components: GoldWeeklyForecastComponents,
        reasons: [String],
        counterRisks: [String],
        modelVersion: String
    ) {
        self.direction = direction
        self.confidence = confidence
        self.startPrice = startPrice
        self.expectedPrice = expectedPrice
        self.expectedReturn = expectedReturn
        self.p10 = p10
        self.p50 = p50
        self.p90 = p90
        self.generatedAt = generatedAt
        self.targetDate = targetDate
        self.dataUpdatedAt = dataUpdatedAt
        self.currentPriceSource = currentPriceSource
        self.historySource = historySource
        self.sourceCompatibility = sourceCompatibility
        self.components = components
        self.reasons = reasons
        self.counterRisks = counterRisks
        self.modelVersion = modelVersion
    }
}

public struct GoldWeeklyForecastSnapshot: Sendable, Equatable {
    public let status: GoldWeeklyForecastStatus
    public let forecast: GoldWeeklyForecast?
    public let backtest: GoldWeeklyForecastBacktestSummary?
    public let message: String
    public let updatedAt: Date

    public init(
        status: GoldWeeklyForecastStatus,
        forecast: GoldWeeklyForecast?,
        backtest: GoldWeeklyForecastBacktestSummary?,
        message: String,
        updatedAt: Date
    ) {
        self.status = status
        self.forecast = forecast
        self.backtest = backtest
        self.message = message
        self.updatedAt = updatedAt
    }
}

extension GoldWeeklyForecastSnapshot {
    /// 非 ready 快照的安全工厂：不携带 forecast 和 backtest。
    public static func unavailable(
        status: GoldWeeklyForecastStatus,
        message: String,
        now: Date
    ) -> Self {
        precondition(status != .ready)
        return Self(status: status, forecast: nil, backtest: nil, message: message, updatedAt: now)
    }
}

// MARK: - 上海日历

extension Calendar {
    public static var goldShanghai: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        return calendar
    }
}

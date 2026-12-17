import Foundation

// MARK: - 持久化记录

/// 一周预测正式记录：每个上海自然日 + 模型版本最多一条。
public struct GoldWeeklyForecastRecord: Codable, Identifiable, Sendable, Equatable {
    public enum Status: String, Codable, Sendable {
        case pending, validated, expired
    }

    public let id: UUID
    public let forecast: GoldWeeklyForecast
    public let backtest: GoldWeeklyForecastBacktestSummary
    public var status: Status
    public var resolvedAt: Date?
    public var endPrice: Double?
    public var actualReturn: Double?
    public var actualDirection: GoldWeeklyForecastDirection?
    public var wasDirectionalHit: Bool?
    public var absoluteReturnError: Double?

    public init(
        id: UUID = UUID(),
        forecast: GoldWeeklyForecast,
        backtest: GoldWeeklyForecastBacktestSummary,
        status: Status = .pending,
        resolvedAt: Date? = nil,
        endPrice: Double? = nil,
        actualReturn: Double? = nil,
        actualDirection: GoldWeeklyForecastDirection? = nil,
        wasDirectionalHit: Bool? = nil,
        absoluteReturnError: Double? = nil
    ) {
        self.id = id
        self.forecast = forecast
        self.backtest = backtest
        self.status = status
        self.resolvedAt = resolvedAt
        self.endPrice = endPrice
        self.actualReturn = actualReturn
        self.actualDirection = actualDirection
        self.wasDirectionalHit = wasDirectionalHit
        self.absoluteReturnError = absoluteReturnError
    }
}

extension GoldWeeklyForecastRecord {
    /// 把持久化记录还原为 ready 快照；updatedAt 固定为生成时间，不得伪装为新预测。
    public func frozenSnapshot(message: String) -> GoldWeeklyForecastSnapshot {
        GoldWeeklyForecastSnapshot(
            status: .ready,
            forecast: forecast,
            backtest: backtest,
            message: message,
            updatedAt: forecast.generatedAt
        )
    }
}

// MARK: - 独立复盘汇总

/// 周预测汇总独立于 30 分钟自动校准，不得与 GoldPredictionLearningStore 相加。
public struct GoldWeeklyForecastSummary: Sendable, Equatable {
    public let totalCount: Int
    public let pendingCount: Int
    public let validatedCount: Int
    public let expiredCount: Int
    public let hitRate: Double?
    public let balancedAccuracy: Double?
    public let averageAbsoluteReturnError: Double?

    public init(
        totalCount: Int,
        pendingCount: Int,
        validatedCount: Int,
        expiredCount: Int,
        hitRate: Double?,
        balancedAccuracy: Double?,
        averageAbsoluteReturnError: Double?
    ) {
        self.totalCount = totalCount
        self.pendingCount = pendingCount
        self.validatedCount = validatedCount
        self.expiredCount = expiredCount
        self.hitRate = hitRate
        self.balancedAccuracy = balancedAccuracy
        self.averageAbsoluteReturnError = averageAbsoluteReturnError
    }
}

import Foundation

public struct GoldCandlestick: Identifiable, Equatable, Sendable {
    public let id = UUID()
    public let open: Double
    public let close: Double
    public let high: Double
    public let low: Double
    public let volume: Int
    public let startDate: Date
    public let endDate: Date
    public let period: CandlePeriod

    public init(
        open: Double,
        close: Double,
        high: Double,
        low: Double,
        volume: Int,
        startDate: Date,
        endDate: Date,
        period: CandlePeriod
    ) {
        self.open = open
        self.close = close
        self.high = high
        self.low = low
        self.volume = volume
        self.startDate = startDate
        self.endDate = endDate
        self.period = period
    }

    public var isUp: Bool { close >= open }
    public var change: Double { close - open }
    public var changePercent: Double { open == 0 ? 0 : change / open * 100 }
}

public enum CandlePeriod: String, CaseIterable, Codable, Sendable {
    case minute5 = "5分钟"
    case minute15 = "15分钟"
    case hour1 = "1小时"
    case day1 = "日线"

    public var intervalSeconds: TimeInterval {
        switch self {
        case .minute5: 300
        case .minute15: 900
        case .hour1: 3600
        case .day1: 86400
        }
    }

    public var displayName: String {
        switch self {
        case .minute5: return LocalizedString.gold("5min")
        case .minute15: return LocalizedString.gold("15min")
        case .hour1: return LocalizedString.gold("1hour")
        case .day1: return LocalizedString.gold("1day")
        }
    }
}

public struct TechnicalSnapshot: Sendable {
    public let sma5: Double?
    public let sma20: Double?
    public let sma60: Double?
    public let ema12: Double?
    public let ema26: Double?
    public let rsi14: Double?
    public let macdLine: Double?
    public let macdSignal: Double?
    public let macdHistogram: Double?
    public let bollingerUpper: Double?
    public let bollingerMiddle: Double?
    public let bollingerLower: Double?
    public let volatility: Double?
    public let roc10: Double?
    public let supportLevel: Double?
    public let resistanceLevel: Double?
    public let timestamp: Date

    public init(
        sma5: Double?,
        sma20: Double?,
        sma60: Double?,
        ema12: Double?,
        ema26: Double?,
        rsi14: Double?,
        macdLine: Double?,
        macdSignal: Double?,
        macdHistogram: Double?,
        bollingerUpper: Double?,
        bollingerMiddle: Double?,
        bollingerLower: Double?,
        volatility: Double?,
        roc10: Double?,
        supportLevel: Double?,
        resistanceLevel: Double?,
        timestamp: Date
    ) {
        self.sma5 = sma5
        self.sma20 = sma20
        self.sma60 = sma60
        self.ema12 = ema12
        self.ema26 = ema26
        self.rsi14 = rsi14
        self.macdLine = macdLine
        self.macdSignal = macdSignal
        self.macdHistogram = macdHistogram
        self.bollingerUpper = bollingerUpper
        self.bollingerMiddle = bollingerMiddle
        self.bollingerLower = bollingerLower
        self.volatility = volatility
        self.roc10 = roc10
        self.supportLevel = supportLevel
        self.resistanceLevel = resistanceLevel
        self.timestamp = timestamp
    }

    public var rsiState: RSIState {
        guard let rsi14 else { return .warmingUp }
        if rsi14 >= 80 { return .extremelyOverbought }
        if rsi14 >= 70 { return .overbought }
        if rsi14 <= 20 { return .extremelyOversold }
        if rsi14 <= 30 { return .oversold }
        return .neutral
    }

    public var macdState: MACDState {
        guard let macdHistogram, let macdLine else { return .warmingUp }
        if macdHistogram > 0 && macdLine > 0 { return .bullishStrong }
        if macdHistogram > 0 { return .bullish }
        if macdHistogram < 0 && macdLine < 0 { return .bearishStrong }
        return .bearish
    }

    public func bollingerPosition(price: Double) -> Double? {
        guard let bollingerUpper, let bollingerLower else { return nil }
        let range = bollingerUpper - bollingerLower
        guard range > 0 else { return 0.5 }
        return min(max((price - bollingerLower) / range, 0), 1)
    }
}

public enum RSIState: String, Sendable {
    case warmingUp = "积累中"
    case extremelyOversold = "极度超卖"
    case oversold = "超卖"
    case neutral = "中性"
    case overbought = "超买"
    case extremelyOverbought = "极度超买"

    public var displayName: String {
        switch self {
        case .warmingUp: return LocalizedString.gold("warming_up")
        case .extremelyOversold: return LocalizedString.gold("extremely_oversold")
        case .oversold: return LocalizedString.gold("oversold")
        case .neutral: return LocalizedString.gold("neutral")
        case .overbought: return LocalizedString.gold("overbought")
        case .extremelyOverbought: return LocalizedString.gold("extremely_overbought")
        }
    }
}

public enum MACDState: String, Sendable {
    case warmingUp = "积累中"
    case bullishStrong = "强势看多"
    case bullish = "看多"
    case bearish = "看空"
    case bearishStrong = "强势看空"

    public var displayName: String {
        switch self {
        case .warmingUp: return LocalizedString.gold("warming_up")
        case .bullishStrong: return LocalizedString.gold("bullish_strong")
        case .bullish: return LocalizedString.gold("bullish")
        case .bearish: return LocalizedString.gold("bearish")
        case .bearishStrong: return LocalizedString.gold("bearish_strong")
        }
    }
}

public struct TradingSignal: Identifiable, Sendable {
    public let id = UUID()
    public let direction: SignalDirection
    public let strength: SignalStrength
    public let score: Double
    public let suggestedEntry: Double?
    public let suggestedStopLoss: Double?
    public let suggestedTakeProfit: Double?
    public let reasons: [String]
    public let timestamp: Date

    public init(
        direction: SignalDirection,
        strength: SignalStrength,
        score: Double,
        suggestedEntry: Double?,
        suggestedStopLoss: Double?,
        suggestedTakeProfit: Double?,
        reasons: [String],
        timestamp: Date
    ) {
        self.direction = direction
        self.strength = strength
        self.score = score
        self.suggestedEntry = suggestedEntry
        self.suggestedStopLoss = suggestedStopLoss
        self.suggestedTakeProfit = suggestedTakeProfit
        self.reasons = reasons
        self.timestamp = timestamp
    }
}

public enum SignalDirection: Sendable {
    case buy
    case sell
    case hold

    public var label: String {
        switch self {
        case .buy: LocalizedString.gold("buy")
        case .sell: LocalizedString.gold("sell")
        case .hold: LocalizedString.gold("hold")
        }
    }
}

public enum SignalStrength: String, Sendable {
    case strong = "强"
    case medium = "中"
    case weak = "弱"
    case neutral = "观望"

    public var displayName: String {
        switch self {
        case .strong: return LocalizedString.gold("strong")
        case .medium: return LocalizedString.gold("medium")
        case .weak: return LocalizedString.gold("weak")
        case .neutral: return LocalizedString.gold("hold")
        }
    }
}

public struct PriceStatistics: Sendable {
    public let currentPrice: Double
    public let periodHigh: Double
    public let periodLow: Double
    public let periodAverage: Double
    public let change: Double
    public let changePercent: Double
    public let maxDrawdown: Double
    public let recordCount: Int
    public let firstRecordDate: Date?
    public let lastUpdateDate: Date?

    public init(
        currentPrice: Double,
        periodHigh: Double,
        periodLow: Double,
        periodAverage: Double,
        change: Double,
        changePercent: Double,
        maxDrawdown: Double,
        recordCount: Int,
        firstRecordDate: Date?,
        lastUpdateDate: Date?
    ) {
        self.currentPrice = currentPrice
        self.periodHigh = periodHigh
        self.periodLow = periodLow
        self.periodAverage = periodAverage
        self.change = change
        self.changePercent = changePercent
        self.maxDrawdown = maxDrawdown
        self.recordCount = recordCount
        self.firstRecordDate = firstRecordDate
        self.lastUpdateDate = lastUpdateDate
    }

    public var trendDescription: String {
        if changePercent > 0.5 { return LocalizedString.gold("strong_up") }
        if changePercent > 0.1 { return LocalizedString.gold("mild_up") }
        if changePercent < -0.5 { return LocalizedString.gold("strong_down") }
        if changePercent < -0.1 { return LocalizedString.gold("mild_down") }
        return LocalizedString.gold("sideways")
    }
}

import Foundation

public struct GoldGlobalSnapshot: Equatable, Sendable {
    /// XAUUSD 现价（美元/盎司）
    public let xauUsd: Double
    /// XAUUSD 昨收（用于算涨跌）
    public let xauPrevClose: Double?
    /// USD/CNY 汇率
    public let usdCny: Double
    /// 美元指数
    public let dollarIndex: Double?
    public let updatedAt: Date

    public init(
        xauUsd: Double,
        xauPrevClose: Double?,
        usdCny: Double,
        dollarIndex: Double?,
        updatedAt: Date
    ) {
        self.xauUsd = xauUsd
        self.xauPrevClose = xauPrevClose
        self.usdCny = usdCny
        self.dollarIndex = dollarIndex
        self.updatedAt = updatedAt
    }

    /// 国际金价折算国内克价：美元/盎司 ÷ 31.1034768 克/盎司 × 汇率。
    public var convertedCnyPerGram: Double {
        xauUsd / 31.1034768 * usdCny
    }

    /// XAUUSD 当日涨跌幅（%），无昨收时为 nil。
    public var xauChangePercent: Double? {
        guard let xauPrevClose, xauPrevClose > 0 else { return nil }
        return (xauUsd - xauPrevClose) / xauPrevClose * 100
    }
}

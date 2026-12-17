import Foundation

public struct GoldPriceQuote: Codable, Equatable, Sendable {
    public var cnyPerGram: Double
    public var updatedAt: Date
    // 官方行情附加信息（回退源不提供时为 nil）
    public var yesterdayPrice: Double?
    public var changeAmount: Double?
    public var changeRatePercent: Double?
    public var isMarketClosed: Bool
    public var source: String

    public init(
        cnyPerGram: Double,
        updatedAt: Date,
        yesterdayPrice: Double? = nil,
        changeAmount: Double? = nil,
        changeRatePercent: Double? = nil,
        isMarketClosed: Bool = false,
        source: String = "CZB-JCJ"
    ) {
        self.cnyPerGram = cnyPerGram
        self.updatedAt = updatedAt
        self.yesterdayPrice = yesterdayPrice
        self.changeAmount = changeAmount
        self.changeRatePercent = changeRatePercent
        self.isMarketClosed = isMarketClosed
        self.source = source
    }
}

public enum GoldPriceError: LocalizedError {
    case invalidResponse
    case apiMessage(String)

    public var errorDescription: String? {
        switch self {
        case .invalidResponse:
            "Invalid gold price response"
        case .apiMessage(let message):
            message
        }
    }
}

import Foundation

public struct GoldPriceRecord: Codable, Identifiable, Equatable, Sendable {
    public let id: UUID
    public let price: Double
    public let timestamp: Date
    public let source: String

    public init(id: UUID = UUID(), price: Double, timestamp: Date = Date(), source: String = "CZB-JCJ") {
        self.id = id
        self.price = price
        self.timestamp = timestamp
        self.source = source
    }
}

import Foundation

/// 单笔黄金买卖记录（grams 买入为正、卖出为负）。
public struct GoldTradeRecord: Codable, Identifiable, Equatable, Sendable {
    public var id: UUID
    public var date: Date
    public var grams: Double
    public var pricePerGram: Double
    public var note: String

    public init(
        id: UUID = UUID(),
        date: Date,
        grams: Double,
        pricePerGram: Double,
        note: String = ""
    ) {
        self.id = id
        self.date = date
        self.grams = grams
        self.pricePerGram = pricePerGram
        self.note = note
    }

    /// 成交金额（正=买入支出，负=卖出回款）。
    public var amount: Double { grams * pricePerGram }

    public var isBuy: Bool { grams >= 0 }
}

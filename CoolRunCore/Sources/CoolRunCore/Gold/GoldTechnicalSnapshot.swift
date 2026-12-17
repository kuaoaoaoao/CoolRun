import Foundation

extension TechnicalIndicators {
    /// App 层的快照组装：把核心指标结果映射到金价分析使用的 `TechnicalSnapshot`。
    public static func buildSnapshot(prices: [Double], currentPrice: Double) -> TechnicalSnapshot {
        let macdResult = macd(prices: prices)
        let bollinger = bollingerBands(prices: prices)
        let lastIndex = prices.count - 1
        let supportResistance = findSupportResistance(prices: prices, currentPrice: currentPrice)

        return TechnicalSnapshot(
            sma5: lastSMA(prices: prices, period: 5),
            sma20: lastSMA(prices: prices, period: 20),
            sma60: lastSMA(prices: prices, period: 60),
            ema12: lastEMA(prices: prices, period: 12),
            ema26: lastEMA(prices: prices, period: 26),
            rsi14: lastRSI(prices: prices),
            macdLine: macdResult.macdLine[lastIndex],
            macdSignal: macdResult.signalLine[lastIndex],
            macdHistogram: macdResult.histogram[lastIndex],
            bollingerUpper: bollinger.upper[lastIndex],
            bollingerMiddle: bollinger.middle[lastIndex],
            bollingerLower: bollinger.lower[lastIndex],
            volatility: annualizedVolatility(prices: prices),
            roc10: roc(prices: prices).last ?? nil,
            supportLevel: supportResistance.support,
            resistanceLevel: supportResistance.resistance,
            timestamp: Date()
        )
    }
}

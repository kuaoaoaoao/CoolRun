package com.coolrun.core.domain

import kotlin.math.ln
import kotlin.math.sqrt

object TechnicalIndicators {
    data class MacdResult(
        val macdLine: List<Double?>,
        val signalLine: List<Double?>,
        val histogram: List<Double?>,
    )

    data class BollingerBands(
        val upper: List<Double?>,
        val middle: List<Double?>,
        val lower: List<Double?>,
    )

    data class SupportResistance(
        val support: Double?,
        val resistance: Double?,
    )

    fun sma(prices: List<Double>, period: Int): List<Double?> {
        if (period <= 0) return List(prices.size) { null }
        if (prices.size < period) return List(prices.size) { null }

        val result = ArrayList<Double?>(prices.size)
        repeat(period - 1) { result.add(null) }
        var sum = prices.take(period).sum()
        result.add(sum / period)

        for (index in period until prices.size) {
            sum += prices[index] - prices[index - period]
            result.add(sum / period)
        }
        return result
    }

    fun lastSma(prices: List<Double>, period: Int): Double? {
        if (period <= 0 || prices.size < period) return null
        return prices.takeLast(period).sum() / period
    }

    fun ema(prices: List<Double>, period: Int): List<Double?> {
        if (period <= 0) return List(prices.size) { null }
        if (prices.size < period) return List(prices.size) { null }

        val multiplier = 2.0 / (period + 1)
        val result = ArrayList<Double?>(prices.size)
        repeat(period - 1) { result.add(null) }
        val seed = prices.take(period).sum() / period
        result.add(seed)

        for (index in period until prices.size) {
            val previous = result.last()
            if (previous == null) {
                result.add(null)
                continue
            }
            result.add((prices[index] - previous) * multiplier + previous)
        }
        return result
    }

    fun lastEma(prices: List<Double>, period: Int): Double? = ema(prices, period).lastOrNull()

    fun rsi(prices: List<Double>, period: Int = 14): List<Double?> {
        if (period <= 0) return List(prices.size) { null }
        if (prices.size <= period) return List(prices.size) { null }

        val gains = ArrayList<Double>()
        val losses = ArrayList<Double>()
        for (index in 1 until prices.size) {
            val change = prices[index] - prices[index - 1]
            gains.add(maxOf(change, 0.0))
            losses.add(maxOf(-change, 0.0))
        }

        val result = ArrayList<Double?>(prices.size)
        repeat(period) { result.add(null) }
        var averageGain = gains.take(period).sum() / period
        var averageLoss = losses.take(period).sum() / period
        result.add(rsiValue(averageGain, averageLoss))

        for (index in period until gains.size) {
            averageGain = (averageGain * (period - 1) + gains[index]) / period
            averageLoss = (averageLoss * (period - 1) + losses[index]) / period
            result.add(rsiValue(averageGain, averageLoss))
        }
        return result.take(prices.size)
    }

    fun lastRsi(prices: List<Double>, period: Int = 14): Double? = rsi(prices, period).lastOrNull()

    private fun rsiValue(averageGain: Double, averageLoss: Double): Double {
        if (averageLoss == 0.0) return if (averageGain == 0.0) 50.0 else 100.0
        val rs = averageGain / averageLoss
        return 100.0 - 100.0 / (1.0 + rs)
    }

    fun macd(
        prices: List<Double>,
        fastPeriod: Int = 12,
        slowPeriod: Int = 26,
        signalPeriod: Int = 9,
    ): MacdResult {
        val fastEma = ema(prices, fastPeriod)
        val slowEma = ema(prices, slowPeriod)

        val macdValues = ArrayList<Double>()
        val macdIndices = ArrayList<Int>()
        for (index in prices.indices) {
            val fast = fastEma[index]
            val slow = slowEma[index]
            if (fast != null && slow != null) {
                macdValues.add(fast - slow)
                macdIndices.add(index)
            }
        }

        val signalEma = ema(macdValues, signalPeriod)
        val macdLine = MutableList<Double?>(prices.size) { null }
        val signalLine = MutableList<Double?>(prices.size) { null }
        val histogram = MutableList<Double?>(prices.size) { null }

        for (index in macdValues.indices) {
            val alignedIndex = macdIndices[index]
            macdLine[alignedIndex] = macdValues[index]
            if (index < signalEma.size) {
                val signal = signalEma[index]
                if (signal != null) {
                    signalLine[alignedIndex] = signal
                    histogram[alignedIndex] = macdValues[index] - signal
                }
            }
        }
        return MacdResult(macdLine, signalLine, histogram)
    }

    fun bollingerBands(prices: List<Double>, period: Int = 20, multiplier: Double = 2.0): BollingerBands {
        val middle = sma(prices, period)
        val upper = ArrayList<Double?>(prices.size)
        val lower = ArrayList<Double?>(prices.size)

        for (index in prices.indices) {
            val mean = middle[index]
            if (mean == null || index < period - 1) {
                upper.add(null)
                lower.add(null)
                continue
            }
            val slice = prices.subList(index - period + 1, index + 1)
            val variance = slice.sumOf { (it - mean) * (it - mean) } / period
            val deviation = sqrt(variance)
            upper.add(mean + multiplier * deviation)
            lower.add(mean - multiplier * deviation)
        }
        return BollingerBands(upper, middle, lower)
    }

    fun annualizedVolatility(prices: List<Double>, period: Int = 20): Double? {
        if (prices.size <= 1) return null
        val returns = logReturns(prices)
        val slice = returns.takeLast(period)
        if (slice.size < 2) return null
        val mean = slice.sum() / slice.size
        val variance = slice.sumOf { (it - mean) * (it - mean) } / (slice.size - 1)
        return sqrt(variance) * sqrt(252.0)
    }

    fun roc(prices: List<Double>, period: Int = 10): List<Double?> {
        if (prices.size <= period) return List(prices.size) { null }
        val result = ArrayList<Double?>(prices.size)
        repeat(period) { result.add(null) }
        for (index in period until prices.size) {
            val previous = prices[index - period]
            result.add(if (previous == 0.0) null else (prices[index] - previous) / previous * 100.0)
        }
        return result
    }

    fun findSupportResistance(
        prices: List<Double>,
        window: Int = 5,
        currentPrice: Double,
    ): SupportResistance {
        if (prices.size <= window * 2 + 1) return SupportResistance(null, null)
        val supports = ArrayList<Double>()
        val resistances = ArrayList<Double>()

        for (index in window until prices.size - window) {
            val value = prices[index]
            val left = prices.subList(index - window, index)
            val right = prices.subList(index + 1, index + window + 1)
            if (left.all { it >= value } && right.all { it >= value } && value < currentPrice) {
                supports.add(value)
            }
            if (left.all { it <= value } && right.all { it <= value } && value > currentPrice) {
                resistances.add(value)
            }
        }

        val support = supports.maxOrNull()
        val resistance = resistances.minOrNull()
        return SupportResistance(support, resistance)
    }

    private fun logReturns(prices: List<Double>): List<Double> {
        val result = ArrayList<Double>(prices.size - 1)
        for (index in 1 until prices.size) {
            val previous = prices[index - 1]
            val current = prices[index]
            if (previous > 0 && current > 0) {
                result.add(ln(current / previous))
            } else {
                result.add(0.0)
            }
        }
        return result
    }
}

package com.coolrun.core.network

import com.coolrun.core.CoolRunJson
import kotlinx.serialization.Serializable
import java.io.IOException
import java.net.HttpURLConnection
import java.net.URL
import java.time.Instant
import java.time.ZoneId
import java.time.ZonedDateTime

@Serializable
data class GoldPriceQuote(
    val cnyPerGram: Double,
    val updatedAt: String,
    val yesterdayPrice: Double? = null,
    val changeAmount: Double? = null,
    val changeRatePercent: Double? = null,
    val isMarketClosed: Boolean = false,
    val source: String = "",
)

class GoldPriceException(message: String) : Exception(message)

@Serializable
data class JdLatestPriceResponse(
    val resultData: JdResultData? = null,
    val success: Boolean = false,
    val resultCode: Int = -1,
    val resultMsg: String? = null,
)

@Serializable
data class JdResultData(
    val datas: JdDatas? = null,
    val status: String? = null,
)

@Serializable
data class JdDatas(
    val price: String,
    val yesterdayPrice: String? = null,
    val upAndDownAmt: String? = null,
    val upAndDownRate: String? = null,
    val demode: Boolean? = null,
    val time: String? = null,
)

@Serializable
data class ZsBankGoldPriceResponse(
    val resultData: ZsResultData,
    val success: Boolean = false,
    val resultCode: Int = -1,
    val resultMsg: String = "",
)

@Serializable
data class ZsResultData(
    val code: String = "",
    val data: ZsGoldData,
    val success: Boolean = false,
)

@Serializable
data class ZsGoldData(
    val lastPrice: Double,
    val tradeDateTime: ZsTradeDateTime,
)

@Serializable
data class ZsTradeDateTime(
    val year: Int,
    val monthValue: Int,
    val dayOfMonth: Int,
    val hour: Int,
    val minute: Int,
    val second: Int,
) {
    fun toInstant(): Instant = ZonedDateTime.of(
        year, monthValue, dayOfMonth, hour, minute, second, 0, ZoneId.of("Asia/Shanghai"),
    ).toInstant()
}

object GoldPriceParser {
    fun parseLatestQuote(payload: String): GoldPriceQuote {
        val response = runCatching { CoolRunJson.decodeFromString(JdLatestPriceResponse.serializer(), payload) }
            .getOrElse { throw GoldPriceException("Invalid latestPrice response: ${it.message}") }
        val datas = response.resultData?.datas
        if (!response.success || response.resultCode != 0 || datas == null) {
            throw GoldPriceException(response.resultMsg ?: "Invalid latestPrice response")
        }
        val price = datas.price.toDoubleOrNull() ?: throw GoldPriceException("Invalid gold price")
        val updatedAt = datas.time?.toLongOrNull()?.let { Instant.ofEpochMilli(it).toString() } ?: Instant.now().toString()
        return GoldPriceQuote(
            cnyPerGram = price,
            updatedAt = updatedAt,
            yesterdayPrice = datas.yesterdayPrice?.toDoubleOrNull(),
            changeAmount = datas.upAndDownAmt?.toDoubleOrNull(),
            changeRatePercent = datas.upAndDownRate?.replace("%", "")?.toDoubleOrNull(),
            isMarketClosed = datas.demode ?: false,
            source = "JD-MS",
        )
    }

    fun parseLegacyQuote(payload: String): GoldPriceQuote {
        val response = runCatching { CoolRunJson.decodeFromString(ZsBankGoldPriceResponse.serializer(), payload) }
            .getOrElse { throw GoldPriceException("Invalid legacy gold response: ${it.message}") }
        if (!response.success || response.resultCode != 0) {
            throw GoldPriceException(response.resultMsg.ifBlank { "Invalid gold response" })
        }
        if (!response.resultData.success || response.resultData.code != "0000") {
            throw GoldPriceException(response.resultMsg.ifBlank { "Invalid gold data" })
        }
        return GoldPriceQuote(
            cnyPerGram = response.resultData.data.lastPrice,
            updatedAt = response.resultData.data.tradeDateTime.toInstant().toString(),
            source = "JDJY",
        )
    }
}

/**
 * 金价行情客户端：优先京东金融 latestPrice，失败时回退旧接口（浙商金条价）。
 */
class GoldPriceClient(
    private val timeoutMs: Int = 10_000,
) {
    fun fetchCnyPerGram(): GoldPriceQuote {
        return try {
            fetchLatestQuote()
        } catch (_: Exception) {
            fetchLegacyQuote()
        }
    }

    fun fetchLatestQuote(): GoldPriceQuote {
        val connection = openConnection("https://ms.jr.jd.com/gw/generic/hj/h5/m/latestPrice")
        try {
            connection.requestMethod = "POST"
            connection.doOutput = true
            connection.setRequestProperty("Content-Type", "application/x-www-form-urlencoded")
            connection.outputStream.use { it.write("reqData={}".toByteArray(Charsets.UTF_8)) }
            val payload = readResponse(connection)
            return GoldPriceParser.parseLatestQuote(payload)
        } finally {
            connection.disconnect()
        }
    }

    fun fetchLegacyQuote(): GoldPriceQuote {
        val connection = openConnection("https://api.jdjygold.com/gw2/generic/produTools/h5/m/getGoldPrice?goldCode=CZB-JCJ")
        try {
            val payload = readResponse(connection)
            return GoldPriceParser.parseLegacyQuote(payload)
        } finally {
            connection.disconnect()
        }
    }

    private fun openConnection(url: String): HttpURLConnection {
        val connection = URL(url).openConnection() as HttpURLConnection
        connection.connectTimeout = timeoutMs
        connection.readTimeout = timeoutMs
        connection.instanceFollowRedirects = true
        return connection
    }

    private fun readResponse(connection: HttpURLConnection): String {
        val code = connection.responseCode
        if (code !in 200..299) throw IOException("HTTP $code")
        return connection.inputStream.bufferedReader(Charsets.UTF_8).use { it.readText() }
    }
}

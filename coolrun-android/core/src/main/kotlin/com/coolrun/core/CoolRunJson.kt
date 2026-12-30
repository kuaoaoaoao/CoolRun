package com.coolrun.core

import kotlinx.serialization.ExperimentalSerializationApi
import kotlinx.serialization.json.Json
import java.time.Instant

@OptIn(ExperimentalSerializationApi::class)
val CoolRunJson: Json = Json {
    ignoreUnknownKeys = true
    encodeDefaults = true
    explicitNulls = false
    prettyPrint = true
}

fun nowIso8601(): String = Instant.now().toString()

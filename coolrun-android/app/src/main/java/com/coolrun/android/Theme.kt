package com.coolrun.android

import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Color

private val Gold = Color(0xFFB8860B)
private val GoldLight = Color(0xFFF2C94C)

private val LightColors = lightColorScheme(
    primary = Gold,
    onPrimary = Color.White,
    primaryContainer = Color(0xFFFFF3C4),
    onPrimaryContainer = Color(0xFF3A2A00),
    secondary = Color(0xFF6B5E3C),
    background = Color(0xFFFAF8F2),
    surface = Color(0xFFFFFBF0),
)

private val DarkColors = darkColorScheme(
    primary = GoldLight,
    onPrimary = Color(0xFF3A2A00),
    primaryContainer = Color(0xFF5A4400),
    onPrimaryContainer = Color(0xFFFFE08A),
    secondary = Color(0xFFD4C59A),
    background = Color(0xFF14130F),
    surface = Color(0xFF1D1B16),
)

@Composable
fun CoolRunTheme(content: @Composable () -> Unit) {
    val dark = isSystemInDarkTheme()
    MaterialTheme(
        colorScheme = if (dark) DarkColors else LightColors,
        content = content,
    )
}

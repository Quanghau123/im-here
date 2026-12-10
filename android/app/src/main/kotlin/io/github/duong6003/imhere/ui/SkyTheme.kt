package io.github.duong6003.imhere.ui

import androidx.compose.material3.LocalContentColor
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Typography
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.remember
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.compositeOver
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.Font
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontVariation
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.sp
import io.github.duong6003.imhere.R

val LocalSky = staticCompositionLocalOf { Sky.Dawn }

private val rounded = FontFamily(
    Font(R.font.nunito_variable, FontWeight.SemiBold, variationSettings = FontVariation.Settings(FontVariation.weight(600))),
    Font(R.font.nunito_variable, FontWeight.Bold, variationSettings = FontVariation.Settings(FontVariation.weight(700))),
)

/** SF Pro roles mapped to platform sans and a Vietnamese-capable rounded face. */
object SkyText {
    val largeTitle = TextStyle(fontFamily = rounded, fontSize = 34.sp, lineHeight = 41.sp, fontWeight = FontWeight.Bold)
    val title = TextStyle(fontFamily = rounded, fontSize = 28.sp, lineHeight = 34.sp,
        fontWeight = FontWeight.SemiBold, fontFeatureSettings = "tnum")
    val title2 = TextStyle(fontFamily = rounded, fontSize = 22.sp, lineHeight = 28.sp, fontWeight = FontWeight.SemiBold)
    val title3 = TextStyle(fontSize = 20.sp, lineHeight = 25.sp, fontWeight = FontWeight.Medium)
    val headline = TextStyle(fontSize = 17.sp, lineHeight = 22.sp, fontWeight = FontWeight.SemiBold)
    val body = TextStyle(fontSize = 17.sp, lineHeight = 22.sp)
    val subheadline = TextStyle(fontSize = 15.sp, lineHeight = 20.sp)
    val roundedSubheadline = subheadline.copy(fontFamily = rounded, fontWeight = FontWeight.SemiBold)
    val footnote = TextStyle(fontSize = 13.sp, lineHeight = 18.sp)
    val roundedFootnote = footnote.copy(fontFamily = rounded, fontWeight = FontWeight.SemiBold, fontFeatureSettings = "tnum")
    val date = footnote.copy(fontWeight = FontWeight.SemiBold, letterSpacing = 1.2.sp)
    val caption = TextStyle(fontSize = 12.sp, lineHeight = 16.sp)
    val caption2 = TextStyle(fontSize = 11.sp, lineHeight = 14.sp, fontWeight = FontWeight.Bold)
    val clock = title.copy(fontSize = 50.sp, lineHeight = 57.sp, letterSpacing = (-1.5).sp)

    internal val material = Typography(
        displayLarge = largeTitle,
        displayMedium = clock,
        displaySmall = title,
        headlineLarge = largeTitle,
        headlineMedium = title,
        headlineSmall = title2,
        titleLarge = title2,
        titleMedium = title3,
        titleSmall = roundedSubheadline,
        bodyLarge = body,
        bodyMedium = subheadline,
        bodySmall = footnote,
        labelLarge = headline,
        labelMedium = footnote.copy(fontWeight = FontWeight.SemiBold),
        labelSmall = caption2,
    )
}

@Composable
fun SkyTheme(sky: Sky, content: @Composable () -> Unit) {
    val colors = remember(sky) {
        val base = if (sky.isDark) darkColorScheme() else lightColorScheme()
        val solidSurface = if (sky.isDark) Color(0xFF1D2044) else Color(0xFFF6F7FB)
        base.copy(
            primary = sky.accentText,
            onPrimary = if (sky.isDark) sky.inkInverse else Color.White,
            primaryContainer = sky.accent.copy(alpha = if (sky.isDark) .18f else .13f).compositeOver(solidSurface),
            onPrimaryContainer = sky.ink,
            secondary = sky.ink,
            onSecondary = sky.inkInverse,
            secondaryContainer = sky.softCardSurface,
            onSecondaryContainer = sky.ink,
            background = sky.colors[4],
            onBackground = sky.ink,
            surface = solidSurface,
            onSurface = sky.ink,
            surfaceVariant = sky.softCardSurface.compositeOver(solidSurface),
            onSurfaceVariant = sky.inkSecondary,
            surfaceTint = Color.Transparent,
            surfaceContainerLowest = solidSurface,
            surfaceContainerLow = solidSurface,
            surfaceContainer = solidSurface,
            surfaceContainerHigh = solidSurface,
            surfaceContainerHighest = sky.ink.copy(alpha = .07f).compositeOver(solidSurface),
            inverseSurface = sky.ink,
            inverseOnSurface = sky.inkInverse,
            outline = sky.inkSecondary,
            outlineVariant = sky.softCardBorder,
            scrim = Sky.photoScrim,
        )
    }

    MaterialTheme(colorScheme = colors, typography = SkyText.material) {
        CompositionLocalProvider(LocalSky provides sky, LocalContentColor provides sky.ink, content = content)
    }
}

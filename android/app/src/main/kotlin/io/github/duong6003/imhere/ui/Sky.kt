package io.github.duong6003.imhere.ui

import androidx.compose.runtime.Composable
import androidx.compose.runtime.produceState
import androidx.compose.ui.graphics.Color
import java.time.LocalTime
import kotlin.math.abs
import kotlinx.coroutines.delay

/** Palettes and tokens from iOS UI/Sky/Sky.swift. */
enum class Sky(
    val title: String,
    val greeting: String,
    val representativeHour: Double,
    val colors: List<Color>,
    internal val sunCore: Color,
    internal val sunGlow: Color,
    internal val horizonGlow: Color,
    internal val companionTop: Color,
    internal val companionBottom: Color,
    internal val cloudBuddyBottom: Color,
) {
    Dawn(
        "Sáng sớm", "Sáng sớm dịu nhẹ", 7.5,
        palette(0x9EB3ED, 0xBDB8F0, 0xDBBDE6, 0xFAC2B3, 0xFFCCA3, 0xFCBDB3, 0xFFE6C7, 0xFFDBB3, 0xFFEBD6),
        rgb(0xFFFDF2), rgb(0xFFD8A8), rgb(0xFFCEA6), rgb(0xFFF8EC), rgb(0xFFD0A8), rgb(0xF4DCEB),
    ),
    Day(
        "Ban ngày", "Nắng chiều dịu", 13.5,
        palette(0x7DB8F2, 0x93C6F5, 0xA9D2F7, 0xC4E0F7, 0xD6E9F7, 0xCFE4F5, 0xF7EFE3, 0xF5F0E8, 0xFAF3EA),
        rgb(0xFFFDF4), rgb(0xFFE8B9), rgb(0xFFD6AE), rgb(0xFFF8E8), rgb(0xFFC896), rgb(0xCFE6FF),
    ),
    Dusk(
        "Hoàng hôn", "Hoàng hôn êm ả", 17.5,
        palette(0xA796DB, 0xBE92CF, 0xD898C2, 0xF19AA6, 0xF8A68E, 0xF29AA0, 0xFFC48A, 0xFFCF96, 0xFFBF8C),
        rgb(0xFFE7BA), rgb(0xF8A68E), rgb(0xFFB385), rgb(0xFFF0E4), rgb(0xF9B096), rgb(0xF6D5D0),
    ),
    Night(
        "Đêm", "Đêm yên tĩnh", 22.0,
        palette(0x0E1230, 0x161A40, 0x1E1C48, 0x1B2150, 0x272A63, 0x231F55, 0x2E2A5E, 0x3A2F66, 0x2A2558),
        rgb(0xF4F1FF), rgb(0xA2A8F5), rgb(0x7260C4), rgb(0xEAE6FF), rgb(0xB0ABFA), rgb(0xC4C0F2),
    );

    enum class Mode(val fixed: Sky?) {
        Auto(null), Dawn(Sky.Dawn), Day(Sky.Day), Dusk(Sky.Dusk), Night(Sky.Night);

        val title: String get() = fixed?.title ?: "Tự động"
    }

    val isDark: Boolean get() = this == Night
    val ink: Color get() = if (isDark) lightInk else darkInk
    val inkSecondary: Color get() = ink.copy(alpha = 0.8f)
    val inkInverse: Color get() = if (isDark) darkInk else lightInk
    val accent: Color get() = rgb(0xF26B33)
    val accentLight: Color get() = rgb(0xF5894E)
    val accentText: Color get() = rgb(if (isDark) 0xFFAD85 else 0x8E2C06)
    val accentRingFill: Color get() = accent.copy(alpha = if (isDark) 0.22f else 0.14f)
    val track: Color get() = ink.copy(alpha = if (isDark) 0.18f else 0.12f)
    val tick: Color get() = ink.copy(alpha = if (isDark) 0.42f else 0.34f)
    val dotBorder: Color get() = if (isDark) darkInk else Color.White
    val surface: Color get() = Color.White.copy(alpha = if (isDark) 0.09f else 0.55f)
    val summaryCardTint: Color get() = Color.White.copy(alpha = if (isDark) 0.05f else 0.24f)
    val softCardSurface: Color get() = Color.White.copy(alpha = if (isDark) 0.07f else 0.28f)
    val softCardBorder: Color get() = Color.White.copy(alpha = if (isDark) 0.14f else 0.46f)
    val viewfinderTop: Color get() = rgb(0x3D3352)
    val viewfinderBottom: Color get() = darkInk
    val viewfinderGlass: Color get() = Color.White.copy(alpha = 0.10f)
    val viewfinderBorder: Color get() = Color.White.copy(alpha = 0.18f)
    val sunburstCore: Color get() = rgb(0xFFF8E6)
    val sunburstGlow: Color get() = accentLight
    val waitingHalo: Color get() = if (isDark) rgb(0xE2E0FF) else accent

    internal val cloudTint: Color get() = if (isDark) rgb(0xC6C2FF) else Color.White
    internal val moonColor: Color get() = rgb(0xF4F1FF)
    internal val moonGlow: Color get() = rgb(0xC8CCFF)
    internal val starColor: Color get() = rgb(0xF5F2FF)
    internal val starWarmColor: Color get() = rgb(0xFFE6C8)
    internal val shootingStarColor: Color get() = rgb(0xFFF6E6)
    internal val companionStroke: Color
        get() = if (isDark) Color.White.copy(alpha = 0.45f) else accent.copy(alpha = 0.28f)
    internal val companionFeature: Color get() = darkInk
    internal val companionBlush: Color
        get() = if (isDark) rgb(0xFF9EB5).copy(alpha = 0.42f) else accent.copy(alpha = 0.34f)
    internal val companionTopAccent: Color
        get() = if (isDark) rgb(0xFFE09E) else accent.copy(alpha = 0.88f)
    internal val cloudBuddyTop: Color get() = if (isDark) rgb(0xF2F0FF) else Color.White

    companion object {
        val onPhoto = Color.White
        val onPhotoSecondary = Color.White.copy(alpha = 0.75f)
        val onPhotoDotInactive = Color.White.copy(alpha = 0.35f)
        val viewfinderInk = Color.White
        val photoScrim = Color.Black
        val shadow = Color.Black
        val detailBackground = Color.Black
        val previewInnerBorder = Color.White.copy(alpha = 0.12f)
        val autoBadgeFill = Color.White.copy(alpha = 0.92f)
        val autoBadgeInk = darkInk

        internal const val GlassLightAlpha = 0.44f
        internal const val GlassDarkAlpha = 0.12f
        internal val companionCrownFill = rgb(0xFFB84D)
        internal val companionCrownStroke = rgb(0xD97A18)
        internal val companionEyeHighlight = Color.White

        fun forHour(hour: Int): Sky = when (hour) {
            in 5..9 -> Dawn
            in 10..15 -> Day
            in 16..18 -> Dusk
            else -> Night
        }

        fun resolve(mode: Mode, at: LocalTime = LocalTime.now()): SkySnapshot {
            mode.fixed?.let { return SkySnapshot(it, it.colors, it.representativeHour) }
            val minute = at.hour * 60 + at.minute
            val active = forHour(at.hour)
            val boundary = transitionHours.firstOrNull { abs(minute - it * 60) < 22.5 }
            val colors = if (boundary == null) {
                active.colors
            } else {
                val raw = ((minute - boundary * 60 + 22.5) / 45.0).toFloat()
                val weight = raw * raw * (3f - 2f * raw)
                forHour(boundary - 1).colors.zip(forHour(boundary).colors) { from, to ->
                    mixSkyColor(from, to, weight)
                }
            }
            return SkySnapshot(active, colors, minute / 60.0)
        }

        private val transitionHours = listOf(5, 10, 16, 19)
    }
}

@ConsistentCopyVisibility
data class SkySnapshot internal constructor(
    val sky: Sky,
    val colors: List<Color>,
    val hour: Double,
)

/** Pass [at] for a deterministic screenshot or a caller-owned clock. */
@Composable
fun rememberSky(mode: Sky.Mode = Sky.Mode.Auto, at: LocalTime? = null): SkySnapshot {
    if (mode.fixed != null || at != null) return Sky.resolve(mode, at ?: LocalTime.MIDNIGHT)

    return produceState(Sky.resolve(mode)) {
        while (true) {
            val now = LocalTime.now()
            value = Sky.resolve(mode, now)
            delay(60_000L - now.second * 1_000L - now.nano / 1_000_000L)
        }
    }.value
}

private val darkInk = rgb(0x1C1A2E)
private val lightInk = rgb(0xF7F2FF)

private fun palette(vararg hexes: Int) = hexes.map(::rgb)
internal fun rgb(hex: Int) = Color(0xFF000000.toInt() or hex)

internal fun mixSkyColor(from: Color, to: Color, weight: Float) = Color(
    red = from.red + (to.red - from.red) * weight,
    green = from.green + (to.green - from.green) * weight,
    blue = from.blue + (to.blue - from.blue) * weight,
)

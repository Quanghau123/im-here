package io.github.duong6003.imhere.ui

import android.os.Build
import androidx.compose.foundation.background
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.BlendMode
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Shape
import androidx.compose.ui.graphics.drawscope.translate
import androidx.compose.ui.graphics.layer.drawLayer
import androidx.compose.ui.graphics.rememberGraphicsLayer
import androidx.compose.ui.platform.LocalInspectionMode
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.IntSize
import androidx.compose.ui.unit.dp
import com.kyant.backdrop.Backdrop
import com.kyant.backdrop.drawBackdrop
import com.kyant.backdrop.drawPlainBackdrop
import com.kyant.backdrop.effects.blur
import com.kyant.backdrop.effects.lens
import com.kyant.backdrop.effects.vibrancy
import kotlin.math.ceil
import kotlin.math.roundToInt

/** Pass a [Backdrop] recorded on a sibling behind the card with Kyant's layerBackdrop. */
@Composable
fun Modifier.glassCard(
    backdrop: Backdrop,
    cornerRadius: Dp,
    sky: Sky = LocalSky.current,
    enabled: Boolean = true,
): Modifier = if (enabled) glass(backdrop, RoundedCornerShape(cornerRadius), sky) else this

/** The caller supplies sizing, semantics and any click interaction. */
@Composable
fun Modifier.glassPill(
    backdrop: Backdrop,
    sky: Sky = LocalSky.current,
): Modifier = glass(backdrop, CircleShape, sky, useLens = false)

@Composable
private fun Modifier.glass(backdrop: Backdrop, shape: Shape, sky: Sky, useLens: Boolean = true): Modifier {
    val tint = Color.White.copy(alpha = if (sky.isDark) Sky.GlassDarkAlpha else Sky.GlassLightAlpha)
    if (LocalInspectionMode.current || LocalStaticGlass.current) return background(tint, shape)

    // Effect chain adapted from Kyant0/AndroidLiquidGlass LiquidButton, Apache-2.0.
    // https://github.com/Kyant0/AndroidLiquidGlass/blob/kmp/app/src/commonMain/kotlin/com/kyant/backdrop/catalog/components/LiquidButton.kt
    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
        return drawBackdrop(
            backdrop = backdrop,
            shape = { shape },
            effects = {
                vibrancy()
                if (useLens) {
                    blur(2.dp.toPx())
                    lens(12.dp.toPx(), 24.dp.toPx())
                } else {
                    blur(10.dp.toPx())
                }
            },
            shadow = null,
            onDrawSurface = { drawRect(tint) },
        )
    }

    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
        return drawPlainBackdrop(
            backdrop = backdrop,
            shape = { shape },
            effects = { blur(12.dp.toPx()) },
            onDrawSurface = { drawRect(tint) },
        )
    }

    // RenderEffect is unavailable on API 26–30. Average shifted samples of the same recorded backdrop.
    val source = rememberGraphicsLayer()
    val horizontal = rememberGraphicsLayer()
    return drawPlainBackdrop(
        backdrop = backdrop,
        shape = { shape },
        effects = {},
        onDrawBackdrop = { drawSource ->
            val step = 3.dp.toPx()
            val padding = ceil(step * 2).toInt()
            val paddedSize = IntSize(size.width.roundToInt() + padding * 2, size.height.roundToInt() + padding * 2)
            source.record(this, layoutDirection, paddedSize) {
                translate(padding.toFloat(), padding.toFloat()) { drawSource() }
            }
            source.alpha = 0.2f
            source.blendMode = BlendMode.Plus
            horizontal.record(this, layoutDirection, paddedSize) {
                for (i in -2..2) translate(left = step * i) { drawLayer(source) }
            }
            horizontal.alpha = 0.2f
            horizontal.blendMode = BlendMode.Plus
            translate(-padding.toFloat(), -padding.toFloat()) {
                for (i in -2..2) translate(top = step * i) { drawLayer(horizontal) }
            }
        },
        onDrawSurface = { drawRect(tint) },
    )
}

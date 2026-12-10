package io.github.duong6003.imhere.ui

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawWithCache
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.RoundRect
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.PathEffect
import androidx.compose.ui.graphics.PathMeasure
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.kyant.backdrop.Backdrop

internal val LocalSkyBackdrop = staticCompositionLocalOf<Backdrop> { error("Missing sky backdrop") }
internal val LocalVisualMotionPaused = staticCompositionLocalOf { true }
internal val floatingTabSpace = 76.dp

@Composable
internal fun Modifier.skyCard(radius: Dp = 24.dp): Modifier {
    val sky = LocalSky.current
    return glassCard(LocalSkyBackdrop.current, radius)
        .border(1.dp, sky.ink.copy(alpha = if (sky.isDark) .12f else .15f), RoundedCornerShape(radius))
}

@Composable
internal fun Modifier.skyPill(): Modifier = glassPill(LocalSkyBackdrop.current)
    .border(1.dp, LocalSky.current.softCardBorder, CircleShape)

@Composable
internal fun GlassAction(
    label: String,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    primary: Boolean = false,
    enabled: Boolean = true,
) {
    val sky = LocalSky.current
    Box(
        modifier.defaultMinSize(minWidth = 44.dp, minHeight = 44.dp).clip(CircleShape)
            .then(if (primary) Modifier.background(sky.ink) else Modifier.skyPill())
            .clickable(enabled = enabled, role = Role.Button, onClick = onClick)
            .padding(horizontal = 18.dp, vertical = 7.dp),
        contentAlignment = Alignment.Center,
    ) {
        Text(label, color = if (primary) sky.inkInverse else sky.ink,
            style = SkyText.subheadline, fontWeight = FontWeight.SemiBold, textAlign = TextAlign.Center)
    }
}

@Composable
internal fun StreakPill(text: String, modifier: Modifier = Modifier) {
    val sky = LocalSky.current
    Row(
        modifier.skyPill().padding(horizontal = 12.dp, vertical = 6.dp),
        horizontalArrangement = Arrangement.spacedBy(5.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Flame(sky.accent)
        Text(text, style = SkyText.roundedFootnote)
    }
}

@Composable
private fun Flame(color: Color) {
    Box(Modifier.size(13.dp, 15.dp).drawWithCache {
        val w = size.width
        val h = size.height
        val outer = Path().apply {
            moveTo(w * .33f, 0f)
            cubicTo(w * .7f, 0f, w, h * .38f, w, h * .62f)
            cubicTo(w, h * 1.12f, 0f, h * 1.12f, 0f, h * .64f)
            cubicTo(0f, h * .46f, w * .17f, h * .29f, w * .22f, h * .22f)
            cubicTo(w * .31f, h * .48f, w * .52f, h * .21f, w * .33f, 0f)
            close()
        }
        onDrawBehind {
            drawPath(outer, color)
            drawOval(Color.White.copy(alpha = .8f), Offset(w * .33f, h * .54f), Size(w * .36f, h * .31f))
        }
    })
}

@Composable
internal fun ProgressRing(
    progress: Float,
    modifier: Modifier = Modifier,
    content: @Composable () -> Unit,
) {
    val sky = LocalSky.current
    Box(modifier, contentAlignment = Alignment.Center) {
        Canvas(Modifier.matchParentSize()) {
            val width = 6.dp.toPx()
            val radius = (size.minDimension - width) / 2
            drawCircle(sky.track, radius, style = Stroke(width))
            if (progress > 0f) {
                drawArc(sky.accent, -90f, progress.coerceAtMost(1f) * 360f, false,
                    Offset(width / 2, width / 2), Size(size.width - width, size.height - width),
                    style = Stroke(width, cap = StrokeCap.Round))
            }
        }
        content()
    }
}

internal fun Modifier.dashedFrame(color: Color, radius: Dp, width: Dp = 2.dp) = drawWithCache {
    val inset = width.toPx() / 2
    val corner = radius.toPx() - inset
    val stroke = Stroke(width.toPx(), pathEffect = PathEffect.dashPathEffect(floatArrayOf(5.dp.toPx(), 5.dp.toPx())))
    onDrawBehind {
        drawRoundRect(color, Offset(inset, inset), Size(size.width - inset * 2, size.height - inset * 2),
            CornerRadius(corner), style = stroke)
    }
}

internal fun Modifier.holdBorder(color: Color, radius: Dp, progress: () -> Float) = drawWithCache {
    val width = 5.dp.toPx()
    val inset = width / 2
    val path = Path().apply {
        addRoundRect(RoundRect(inset, inset, size.width - inset, size.height - inset, CornerRadius(radius.toPx() - inset)))
    }
    val measure = PathMeasure().apply { setPath(path, true) }
    val segment = Path()
    val stroke = Stroke(width, cap = StrokeCap.Round)
    onDrawWithContent {
        drawContent()
        val fraction = progress()
        if (fraction > 0f) {
            segment.reset()
            measure.getSegment(0f, measure.length * fraction, segment)
            drawPath(segment, color, style = stroke)
        }
    }
}

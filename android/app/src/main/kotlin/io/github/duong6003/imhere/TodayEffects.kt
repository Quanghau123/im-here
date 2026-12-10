package io.github.duong6003.imhere

import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxScope
import androidx.compose.foundation.layout.size
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.scale
import androidx.compose.ui.unit.dp
import io.github.duong6003.imhere.ui.LocalReduceMotion
import io.github.duong6003.imhere.ui.LocalSky
import io.github.duong6003.imhere.ui.Motion
import io.github.duong6003.imhere.ui.springFraction
import kotlin.math.pow

internal data class DealFrame(val x: Float, val y: Float, val rotation: Float, val scale: Float)

internal const val checkoutPreviewMillis = 800L
internal const val dealOutMillis = 250
internal const val dealBackMillis = 450
internal val checkoutStack = DealFrame(10f, -6f, 7f, .94f)
internal val reducedCheckoutStack = DealFrame(6f, 0f, 0f, 1f)
private val dealStart = DealFrame(0f, 0f, 0f, 1f)
private val dealPeak = DealFrame(150f, -3f, 4f, .97f)

internal fun checkoutDeal(millis: Float): DealFrame {
    val outward = millis <= dealOutMillis
    val from = if (outward) dealStart else dealPeak
    val to = if (outward) dealPeak else checkoutStack
    val t = if (outward) Motion.easeInOut.transform((millis / dealOutMillis).coerceIn(0f, 1f))
        else springFraction((millis - dealOutMillis) / dealBackMillis, .2f)
    return DealFrame(
        from.x + (to.x - from.x) * t,
        from.y + (to.y - from.y) * t,
        from.rotation + (to.rotation - from.rotation) * t,
        from.scale + (to.scale - from.scale) * t,
    )
}

internal data class MoteSpec(
    val dx: Float, val dy: Float, val lift: Float, val delay: Int, val duration: Int, val radius: Float,
)

internal val sunburstMotes = listOf(
    MoteSpec(-72f, 0f, -42f, 60, 700, 3.4f),
    MoteSpec(-48f, -10f, -54f, 90, 740, 2.8f),
    MoteSpec(-22f, 6f, -38f, 120, 680, 3.6f),
    MoteSpec(4f, -6f, -48f, 140, 760, 3f),
    MoteSpec(28f, 4f, -32f, 170, 720, 3.5f),
    MoteSpec(52f, -8f, -44f, 190, 780, 2.9f),
    MoteSpec(74f, 2f, -28f, 220, 740, 3.2f),
    MoteSpec(-10f, -14f, -58f, 240, 780, 2.7f),
)

internal data class Mote(val center: Offset, val alpha: Float, val radius: Float)

internal fun MoteSpec.frame(millis: Float, width: Float, height: Float): Mote? {
    val local = millis - delay
    if (local < 0 || local > duration) return null
    val t = local / duration
    val eased = 1f - (1f - t).pow(3)
    val origin = Offset(width * .5f + dx, height * .48f + dy)
    val target = Offset(width - 56f, 26f)
    val control = Offset((origin.x + target.x) * .5f + dx * .25f, minOf(origin.y, target.y) + lift)
    val remaining = 1f - eased
    return Mote(
        origin * (remaining * remaining) + control * (2f * remaining * eased) + target * (eased * eased),
        minOf(1f, t / .22f) * minOf(1f, (1f - t) / .45f),
        radius * (.65f + .5f * eased),
    )
}

private val glow = Color(0xFFF5894E)
private val core = Color(0xFFFFF8E6)

@Composable
internal fun BoxScope.SunburstMotes(trigger: CaptureFeedback?) {
    if (trigger == null || LocalReduceMotion.current) return
    val clock = remember(trigger) { Animatable(0f) }
    LaunchedEffect(clock) { clock.animateTo(1050f, tween(1050, easing = LinearEasing)) }
    Canvas(Modifier.matchParentSize()) {
        val millis = clock.value
        for (spec in sunburstMotes) {
            val mote = spec.frame(millis, size.width.toDp().value, size.height.toDp().value) ?: continue
            val point = Offset(mote.center.x.dp.toPx(), mote.center.y.dp.toPx())
            val radius = (mote.radius * 2).dp.toPx()
            drawCircle(Brush.radialGradient(listOf(core.copy(alpha = .95f * mote.alpha),
                glow.copy(alpha = .55f * mote.alpha), glow.copy(alpha = 0f)), point, radius), radius, point)
        }
    }
}

@Composable
internal fun BoxScope.SunburstRing(trigger: CaptureFeedback?) {
    if (trigger == null) return
    val reduced = LocalReduceMotion.current
    val duration = if (reduced) 350 else 720
    val clock = remember(trigger, reduced) { Animatable(0f) }
    LaunchedEffect(clock) { clock.animateTo(1f, tween(duration, easing = LinearEasing)) }
    Canvas(Modifier.matchParentSize()) {
        val t = clock.value
        val cubic = Motion.easeInOut.transform(t)
        val alpha = if (reduced) .32f * minOf(t / .4f, (1f - t) / .6f) else .88f * (1f - cubic)
        if (alpha > 0f) {
            val inset = 1.25.dp.toPx()
            scale(if (reduced) 1f else 1f + .24f * cubic) {
                drawRoundRect(glow.copy(alpha = alpha), Offset(inset, inset),
                    Size(size.width - inset * 2, size.height - inset * 2),
                    CornerRadius(32.dp.toPx() - inset), style = Stroke(inset * 2))
            }
        }
    }
}

@Composable
internal fun BoxScope.WaitingHalo() {
    val reduced = LocalReduceMotion.current
    val color = LocalSky.current.accent
    val pulse = remember { Animatable(0f) }
    LaunchedEffect(reduced) {
        if (!reduced) {
            while (true) {
                pulse.animateTo(1f, tween(3400, easing = Motion.easeInOut))
                pulse.animateTo(0f, tween(3400, easing = Motion.easeInOut))
            }
        }
    }
    Canvas(Modifier.matchParentSize()) {
        val t = pulse.value
        val radius = size.minDimension * .5f * if (reduced) 1f else (.92f + .16f * t)
        val opacity = if (reduced) .85f else .72f + .28f * t
        drawCircle(Brush.radialGradient(listOf(color.copy(alpha = .28f * opacity),
            color.copy(alpha = 0f)), center, radius), radius)
    }
}

package io.github.duong6003.imhere.ui

import android.graphics.Matrix
import androidx.compose.animation.Crossfade
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.CubicBezierEasing
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.size
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.remember
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.geometry.RoundRect
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.PathOperation
import androidx.compose.ui.graphics.TransformOrigin
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.asAndroidPath
import android.graphics.Bitmap
import androidx.core.graphics.createBitmap
import androidx.compose.ui.graphics.Canvas as DrawCanvas
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.graphics.drawscope.CanvasDrawScope
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.clipPath
import androidx.compose.ui.graphics.drawscope.rotate
import androidx.compose.ui.graphics.drawscope.scale
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import kotlinx.coroutines.delay

enum class Companion(val title: String) {
    Off("Không có"), Dom("Đốm"), Cloud("Mây"), Sparrow("Sẻ"), Cat("Miu"), Panda("Gấu Ú"),
}

enum class CompanionMood {
    Waiting, Happy, Joy, Sleeping;

    companion object {
        fun forWaiting(sky: Sky): CompanionMood = if (sky.isDark) Sleeping else Waiting
    }
}

/** Decorative vector, using the 64 × 60 view box from iOS CompanionView.swift. */
@Composable
fun CompanionView(
    sky: Sky,
    mood: CompanionMood,
    modifier: Modifier = Modifier,
    kind: Companion = Companion.Dom,
    size: Dp = 44.dp,
    hasCrown: Boolean = false,
    isPerched: Boolean = false,
    isStatic: Boolean = LocalAmbientPaused.current,
    celebrate: Boolean = false,
) {
    if (kind == Companion.Off) return

    val reduced = LocalReduceMotion.current
    var joy by remember(celebrate) { mutableStateOf(celebrate) }
    val clock = remember(celebrate, reduced) { Animatable(if (celebrate && !reduced) 0f else 760f) }
    LaunchedEffect(celebrate) {
        if (celebrate) {
            delay(1050)
            joy = false
        }
    }
    LaunchedEffect(clock) {
        if (celebrate && !reduced) clock.animateTo(760f, tween(760, easing = LinearEasing))
    }
    Box(modifier.size(size, size * (60f / 64f))) {
        Crossfade(if (joy) CompanionMood.Joy else mood,
            modifier = Modifier.matchParentSize().graphicsLayer {
                val pose = companionHop(clock.value)
                scaleX = pose.scaleX
                scaleY = pose.scaleY
                translationY = pose.y.dp.toPx()
                transformOrigin = TransformOrigin(.5f, 1f)
            },
            animationSpec = tween(250, easing = Motion.easeInOut), label = "Nét mặt linh vật",
        ) { expression ->
            CompanionBody(sky, expression, Modifier.size(size, size * (60f / 64f)), kind, hasCrown, isPerched, isStatic || reduced)
        }
        if (celebrate && !reduced) Canvas(Modifier.matchParentSize()) {
            val time = clock.value
            for ((index, spark) in hopSparks.withIndex()) {
                val elapsed = time - (80 + index * 60)
                if (elapsed <= 0f || elapsed >= 560f) continue
                val travel = Motion.easeInOut.transform(elapsed / 560f)
                val opacity = if (elapsed <= 180f) elapsed / 180f else 1f -
                    Motion.easeInOut.transform((elapsed - 180f) / 380f)
                val x = center.x + (spark.first * travel).dp.toPx()
                val y = this.size.height * .02f + (6f + (spark.second - 6f) * travel).dp.toPx()
                val r = (spark.third * (.35f + travel * .75f) / 2).dp.toPx()
                drawPath(figure(Offset(x, y - r)) {
                    quad(Offset(x + r, y), Offset(x + r * .22f, y - r * .22f))
                    quad(Offset(x, y + r), Offset(x + r * .22f, y + r * .22f))
                    quad(Offset(x - r, y), Offset(x - r * .22f, y + r * .22f))
                    quad(Offset(x, y - r), Offset(x - r * .22f, y - r * .22f))
                }, Color(0xFFFFB84D).copy(alpha = opacity))
            }
        }
    }
}

private val hopSparks = listOf(Triple(-20f, -14f, 11f), Triple(2f, -24f, 13f), Triple(22f, -12f, 10f))

@Composable
private fun CompanionBody(
    sky: Sky,
    mood: CompanionMood,
    modifier: Modifier,
    kind: Companion,
    hasCrown: Boolean,
    isPerched: Boolean,
    isStatic: Boolean,
) {
    val blinks = !isStatic && (mood == CompanionMood.Waiting || mood == CompanionMood.Happy)
    val eyeScale = remember { Animatable(1f) }
    if (blinks) {
        LaunchedEffect(kind, mood) {
            eyeScale.snapTo(1f)
            while (true) {
                delay(4_800)
                eyeScale.animateTo(0.12f, tween(70, easing = CubicBezierEasing(0.42f, 0f, 1f, 1f)))
                eyeScale.animateTo(1f, tween(120, easing = CubicBezierEasing(0f, 0f, 0.58f, 1f)))
            }
        }
    }

    val artwork = remember(kind, sky, mood, hasCrown, isPerched) {
        CompanionArtwork(kind, sky, mood, hasCrown, isPerched)
    }
    Canvas(modifier) {
        drawCompanion(artwork, kind, sky, mood, hasCrown, isPerched, if (blinks) eyeScale.value else 1f)
    }
}

internal fun companionBitmap(kind: Companion, sky: Sky, mood: CompanionMood, density: Float): Bitmap {
    val pixels = (44 * density).toInt().coerceIn(44, 176)
    val bitmap = createBitmap(pixels, pixels)
    val artwork = CompanionArtwork(kind, sky, mood, hasCrown = false, isPerched = false)
    CanvasDrawScope().draw(Density(density), LayoutDirection.Ltr, DrawCanvas(bitmap.asImageBitmap()),
        Size(pixels.toFloat(), pixels.toFloat())) {
        drawCompanion(artwork, kind, sky, mood, hasCrown = false, isPerched = false, blink = 1f)
    }
    return bitmap
}

private fun DrawScope.drawCompanion(
    artwork: CompanionArtwork, kind: Companion, sky: Sky, mood: CompanionMood,
    hasCrown: Boolean, isPerched: Boolean, blink: Float,
) {
    val sx = size.width / 64f
    val sy = size.height / 60f
    if (sx <= 0f || sy <= 0f) return
    val original = kind == Companion.Dom || kind == Companion.Cloud
    val minStroke = 1.dp.toPx() / sx
    val eyeAnchor = Offset(32f, if (original) 30f else 31.5f)
    scale(sx, sy, Offset.Zero) {
        rotate(artwork.tilt, Offset(32f, 35f)) {
            val drawing = CompanionDrawing(this)
            if (original) {
                drawing.drawOriginal(sky, mood, kind == Companion.Cloud, hasCrown, isPerched, minStroke)
            } else {
                artwork.draw(drawing)
            }
            scale(1f, blink, eyeAnchor) {
                if (original) drawing.drawOriginalEyes(sky, mood, minStroke)
                else artwork.drawEyes(drawing)
            }
        }
    }
}

private val dropBody = figure(Offset(12f, 36f)) {
    cubic(Offset(32f, 13f), Offset(12f, 22.5f), Offset(21f, 13f))
    cubic(Offset(52f, 36f), Offset(43f, 13f), Offset(52f, 22.5f))
    cubic(Offset(32f, 52f), Offset(52f, 46.5f), Offset(44.5f, 52f))
    cubic(Offset(12f, 36f), Offset(19.5f, 52f), Offset(12f, 46.5f))
}

private val cloudBody by lazy {
    Path().apply {
        addRoundRect(RoundRect(Rect(11f, 33f, 53f, 52f), CornerRadius(9.5f)))
    }.union(oval(21f, 34f, 20f, 20f))
        .union(oval(33f, 27f, 28f, 28f))
        .union(oval(44f, 33f, 20f, 20f))
}

internal fun crownPath() = figure(Offset(22.5f, 13.5f)) {
    lineTo(25.5f, 6.5f)
    lineTo(32f, 10.8f)
    lineTo(38.5f, 6.5f)
    lineTo(41.5f, 13.5f)
}

private val dropCrescent = Path().apply {
    val radius = 4.6f
    val cut = Offset(32f + radius * 0.42f, 7.2f - radius * 0.35f)
    arcTo(Rect(Offset(32f, 7.2f), radius), -40f, 255f, false)
    arcTo(Rect(cut, radius * 0.85f), 190f, -215f, false)
    close()
}

private fun CompanionDrawing.drawOriginal(
    sky: Sky,
    mood: CompanionMood,
    cloud: Boolean,
    hasCrown: Boolean,
    isPerched: Boolean,
    minStroke: Float,
) {
    when {
        hasCrown -> fill(crownPath(), Sky.companionCrownFill, Sky.companionCrownStroke, maxOf(minStroke, 1.2f))
        !cloud && sky.isDark -> fill(dropCrescent, sky.companionTopAccent)
        !cloud -> fill(oval(32f, 8.5f, 6.8f, 6.8f), sky.companionTopAccent)
    }

    val body = if (cloud) cloudBody else dropBody
    val top = if (cloud) sky.cloudBuddyTop else sky.companionTop
    val bottom = if (cloud) sky.cloudBuddyBottom else sky.companionBottom
    gradient(body, top, bottom, sky.companionStroke, maxOf(minStroke, 1.5f), Rect(0f, 0f, 64f, 60f))
    for (x in listOf(18.5f, 45.5f)) {
        fill(oval(x, 35.5f, 6.8f, 4.2f), sky.companionBlush)
    }

    val ink = sky.companionFeature
    when (mood) {
        CompanionMood.Sleeping -> fill(oval(32f, 36.2f, 3f, 2.2f), ink.opacity(0.72f))
        CompanionMood.Waiting -> stroke(
            arc(Offset(29.5f, 36.2f), Offset(34.5f, 36.2f), Offset(32f, 38.4f)),
            ink, maxOf(1.3f * minStroke, 2.1f),
        )
        CompanionMood.Happy, CompanionMood.Joy -> stroke(
            arc(Offset(28.5f, 35.5f), Offset(35.5f, 35.5f), Offset(32f, 39.2f)),
            ink, maxOf(1.4f * minStroke, 2.2f),
        )
    }
    if (isPerched) {
        for (x in listOf(19f, 45f)) {
            fill(oval(x, 49.5f, 12.4f, 8f), sky.companionTop, sky.companionStroke, maxOf(0.8f * minStroke, 1.3f))
        }
    }
}

private fun CompanionDrawing.drawOriginalEyes(sky: Sky, mood: CompanionMood, minStroke: Float) {
    val ink = sky.companionFeature
    for (x in listOf(24f, 40f)) {
        when (mood) {
            CompanionMood.Waiting, CompanionMood.Happy -> {
                fill(oval(x, 30.2f, 5.3f, 5.3f), ink)
                fill(oval(x + 0.9f, 29.2f, 1.8f, 1.8f), Sky.companionEyeHighlight)
            }
            CompanionMood.Joy -> stroke(
                arc(Offset(x - 3f, 31.2f), Offset(x + 3f, 31.2f), Offset(x, 27.6f)),
                ink, maxOf(1.5f * minStroke, 2.5f),
            )
            CompanionMood.Sleeping -> stroke(
                arc(Offset(x - 3f, 30.2f), Offset(x + 3f, 30.2f), Offset(x, 33.4f)),
                ink, maxOf(1.3f * minStroke, 2.2f),
            )
        }
    }
}

internal fun figure(start: Offset, closed: Boolean = true, draw: Path.() -> Unit) = Path().apply {
    moveTo(start.x, start.y)
    draw()
    if (closed) close()
}

internal fun line(from: Offset, to: Offset) = figure(from, closed = false) { lineTo(to.x, to.y) }
internal fun arc(from: Offset, to: Offset, control: Offset) = figure(from, closed = false) { quad(to, control) }

internal fun lens(halfWidth: Float, y: Float, top: Float, bottom: Float): Path {
    val left = Offset(32f - halfWidth, y)
    val right = Offset(32f + halfWidth, y)
    return figure(left) {
        quad(right, Offset(32f, top))
        quad(left, Offset(32f, bottom))
    }
}

internal fun oval(x: Float, y: Float, width: Float, height: Float) = Path().apply {
    addOval(Rect(x - width / 2, y - height / 2, x + width / 2, y + height / 2))
}

internal fun rect(x: Float, y: Float, width: Float, height: Float) = Path().apply {
    addRect(Rect(x, y, x + width, y + height))
}

internal fun Path.quad(to: Offset, control: Offset) = quadraticTo(control.x, control.y, to.x, to.y)
internal fun Path.cubic(to: Offset, control1: Offset, control2: Offset) =
    cubicTo(control1.x, control1.y, control2.x, control2.y, to.x, to.y)

internal fun Path.union(other: Path) = Path.combine(PathOperation.Union, this, other)
internal val Path.mirrored: Path get() = transformed(Matrix().apply { setScale(-1f, 1f, 32f, 0f) })
internal fun Path.rotated(degrees: Float, pivot: Offset) =
    transformed(Matrix().apply { setRotate(degrees, pivot.x, pivot.y) })

private fun Path.transformed(matrix: Matrix) = Path().also {
    asAndroidPath().transform(matrix, it.asAndroidPath())
}

internal fun Color.opacity(alpha: Float) = copy(alpha = this.alpha * alpha)

internal class CompanionDrawing(private val scope: DrawScope) {
    fun clipped(path: Path, draw: () -> Unit) = scope.clipPath(path) { draw() }

    fun fill(path: Path, color: Color, stroke: Color = Color.Transparent, width: Float = 0f) {
        scope.drawPath(path, color)
        if (width > 0f) stroke(path, stroke, width)
    }

    fun gradient(
        path: Path, top: Color, bottom: Color, stroke: Color = Color.Transparent,
        width: Float = 0f, bounds: Rect = path.getBounds(),
    ) {
        scope.drawPath(path, Brush.verticalGradient(listOf(top, bottom), bounds.top, bounds.bottom))
        if (width > 0f) stroke(path, stroke, width)
    }

    fun stroke(path: Path, color: Color, width: Float) {
        scope.drawPath(path, color, style = Stroke(width, cap = StrokeCap.Round, join = StrokeJoin.Round))
    }
}

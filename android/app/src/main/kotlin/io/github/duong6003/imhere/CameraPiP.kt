package io.github.duong6003.imhere

import androidx.compose.animation.Crossfade
import androidx.compose.animation.core.animateOffsetAsState
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.snap
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.draw.scale
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.geometry.RoundRect
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.PathEffect
import androidx.compose.ui.graphics.PathMeasure
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.input.pointer.positionChange
import androidx.compose.ui.input.pointer.util.VelocityTracker
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.semantics.CustomAccessibilityAction
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.customActions
import androidx.compose.ui.semantics.onClick
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.dp
import io.github.duong6003.imhere.core.PiPCorner
import io.github.duong6003.imhere.ui.LocalReduceMotion
import io.github.duong6003.imhere.ui.LocalSky
import io.github.duong6003.imhere.ui.Motion
import io.github.duong6003.imhere.ui.Sky
import io.github.duong6003.imhere.ui.SkyText
import kotlin.math.roundToInt

internal enum class PiPSurface(val fraction: Float, val inset: Int, val radius: Int, val stroke: Float) {
    Finder(.28f, 14, 18, 2f),
    Detail(.28f, 14, 18, 2f),
    Film(.30f, 12, 16, 1.5f),
    Grid(.30f, 4, 4, 1f);

    fun radius(corner: PiPCorner) = if (this == Detail && corner == PiPCorner.bottomLeading) 16 else radius

    fun bottomInset(corner: PiPCorner): Int = when {
        this == Film && corner.isBottom -> 54
        this == Detail && corner == PiPCorner.bottomLeading -> 56
        else -> inset
    }
}

private fun Offset.limited(distance: Float): Offset {
    val length = getDistance()
    return if (length > distance) this * (distance / length) else this
}

@Composable
internal fun CameraPiP(
    corner: PiPCorner,
    surface: PiPSurface,
    description: String? = null,
    dashed: Boolean = false,
    activeProgress: (() -> Float)? = null,
    onSwap: (() -> Unit)? = null,
    onMove: ((PiPCorner) -> Unit)? = null,
    onDrag: (Boolean) -> Unit = {},
    swapTrigger: Any? = null,
    content: @Composable () -> Unit,
) {
    val reduced = LocalReduceMotion.current
    val swapScale = remember { Animatable(1f) }
    var previousSwap by remember { mutableStateOf(swapTrigger) }
    LaunchedEffect(swapTrigger, reduced) {
        val changed = swapTrigger != previousSwap
        previousSwap = swapTrigger
        if (changed && swapTrigger != null && !reduced) {
            swapScale.snapTo(.94f)
            swapScale.animateTo(1f, Motion.spring(320, .14f))
        } else swapScale.snapTo(1f)
    }
    val density = LocalDensity.current
    val sky = LocalSky.current
    val haptic = LocalHapticFeedback.current
    val swap by rememberUpdatedState(onSwap)
    val move by rememberUpdatedState(onMove)
    val dragCallback by rememberUpdatedState(onDrag)
    var drag by remember { mutableStateOf<Offset?>(null) }
    var target by remember { mutableStateOf<PiPCorner?>(null) }
    BoxWithConstraints(Modifier.fillMaxSize()) {
        val pipWidth = maxWidth * surface.fraction
        val frame = with(density) { Offset(maxWidth.toPx(), maxHeight.toPx()) }
        val pipSize = with(density) { Offset(pipWidth.toPx(), (pipWidth / selfieRatio).toPx()) }
        val inset = with(density) { surface.inset.dp.toPx() }
        val currentCorner by rememberUpdatedState(corner)
        val canMove = onMove != null
        fun anchor(at: PiPCorner): Offset {
            val bottom = with(density) { surface.bottomInset(at).dp.toPx() }
            return Offset(
                if (at.isTrailing) frame.x - pipSize.x - inset else inset,
                if (at.isBottom) (frame.y - pipSize.y - bottom).coerceAtLeast(inset) else inset,
            )
        }
        fun near(position: Offset): PiPCorner {
            val center = position + pipSize / 2f
            return nearestPiPCorner(center.x, center.y, frame.x, frame.y)
        }
        fun moveTo(at: PiPCorner) {
            haptic.performHapticFeedback(HapticFeedbackType.SegmentTick)
            move?.invoke(at)
        }
        val radius = surface.radius(corner)
        val shape = RoundedCornerShape(radius.dp)
        val position by animateOffsetAsState(
            drag ?: anchor(corner),
            when {
                drag != null || !canMove -> snap()
                reduced -> tween(200, easing = Motion.easeOut)
                else -> Motion.spring(380, .18f)
            }, label = "Góc ô nhỏ",
        )
        val drawnTarget = target
        if (drawnTarget != null) for (at in PiPCorner.entries) {
            val offset = anchor(at)
            val selected = drawnTarget == at
            Box(
                Modifier.offset { IntOffset(offset.x.roundToInt(), offset.y.roundToInt()) }
                    .width(pipWidth).aspectRatio(selfieRatio).clip(shape)
                    .background(if (selected) sky.accent.copy(alpha = .22f) else Color.Black.copy(alpha = .16f))
                    .pipRim(if (selected) sky.accent else Sky.onPhoto.copy(alpha = .55f), radius, if (selected) 2.5f else 1f, true),
                contentAlignment = Alignment.Center,
            ) {
                Text(at.spoken.replaceFirstChar { it.uppercaseChar() }, color = Sky.onPhoto, style = SkyText.caption)
            }
        }
        val interaction = when {
            canMove -> Modifier
                .semantics {
                    role = Role.Button
                    contentDescription = description.orEmpty()
                    onClick("Đổi ảnh chính") { swap?.invoke(); true }
                    customActions = listOf(CustomAccessibilityAction("Đổi ảnh chính") { swap?.invoke(); true }) +
                        PiPCorner.entries.filter { it != corner }.map { at ->
                            CustomAccessibilityAction("Chuyển ô nhỏ sang góc ${at.spoken}") { moveTo(at); true }
                        }
                }
                .pointerInput(frame, pipSize) {
                    awaitEachGesture {
                        val down = awaitFirstDown()
                        down.consume()
                        val origin = anchor(currentCorner)
                        val threshold = 10.dp.toPx()
                        val overshoot = 12.dp.toPx()
                        val velocity = VelocityTracker()
                        var travel = Offset.Zero
                        velocity.addPosition(down.uptimeMillis, travel)
                        try {
                            while (true) {
                                val pointer = awaitPointerEvent().changes.firstOrNull { it.id == down.id } ?: break
                                if (pointer.isConsumed) break
                                travel += pointer.positionChange()
                                velocity.addPosition(pointer.uptimeMillis, travel)
                                pointer.consume()
                                if (drag == null && travel.getDistance() >= threshold) {
                                    dragCallback(true)
                                    haptic.performHapticFeedback(HapticFeedbackType.GestureThresholdActivate)
                                    drag = origin
                                }
                                if (drag != null) {
                                    val raw = origin + travel
                                    drag = Offset(
                                        inset + (raw.x - inset).coerceIn(-overshoot, (frame.x - pipSize.x - 2 * inset).coerceAtLeast(0f) + overshoot),
                                        inset + (raw.y - inset).coerceIn(-overshoot, (frame.y - pipSize.y - 2 * inset).coerceAtLeast(0f) + overshoot),
                                    )
                                    val next = near(raw)
                                    if (target != next) haptic.performHapticFeedback(HapticFeedbackType.SegmentTick)
                                    target = next
                                }
                                if (!pointer.pressed) {
                                    if (drag == null) swap?.invoke() else {
                                        val speed = velocity.calculateVelocity()
                                        val slide = (Offset(speed.x, speed.y) * .15f).limited(120.dp.toPx())
                                        moveTo(near(origin + travel + slide))
                                    }
                                    break
                                }
                            }
                        } finally {
                            drag = null
                            target = null
                            dragCallback(false)
                        }
                    }
                }
            onSwap != null -> Modifier.clickable(role = Role.Button, onClickLabel = "Đổi ảnh chính", onClick = onSwap)
                .semantics { contentDescription = description.orEmpty() }
            else -> Modifier
        }
        Box(
            Modifier.offset { IntOffset(position.x.roundToInt(), position.y.roundToInt()) }
                .width(pipWidth).aspectRatio(selfieRatio)
                .scale(if (reduced) 1f else if (drag != null) 1.04f else swapScale.value)
                .then(if (surface == PiPSurface.Grid) Modifier else Modifier.shadow(if (drag != null) 12.dp else 6.dp, shape))
                .clip(shape).then(interaction)
                .pipRim(Sky.onPhoto.copy(alpha = if (dashed) .75f else .92f), radius, surface.stroke, dashed, sky.accent, activeProgress),
            contentAlignment = Alignment.Center,
        ) {
            content()
            if (onSwap != null) {
                Box(Modifier.align(Alignment.BottomEnd).padding(7.dp).size(20.dp)
                    .background(Sky.photoScrim.copy(alpha = .65f), CircleShape), contentAlignment = Alignment.Center) {
                    Icon(painterResource(R.drawable.ic_pip_swap), null, Modifier.size(12.dp), Sky.onPhoto)
                }
            }
        }
    }
}

private fun Modifier.pipRim(
    color: Color, radius: Int, stroke: Float, dashed: Boolean,
    accent: Color = Color.Transparent, progress: (() -> Float)? = null,
) = drawWithContent {
    drawContent()
    val line = stroke.dp.toPx()
    val rounding = (radius.dp.toPx() - line / 2).coerceAtLeast(0f)
    val path = Path().apply {
        addRoundRect(RoundRect(Rect(line / 2, line / 2, size.width - line / 2, size.height - line / 2),
            CornerRadius(rounding)))
    }
    val dash = if (dashed) PathEffect.dashPathEffect(floatArrayOf(5.dp.toPx(), 4.dp.toPx())) else null
    drawPath(path, color, style = Stroke(line, pathEffect = dash))
    if (progress != null) {
        val measure = PathMeasure().apply { setPath(path, true) }
        val segment = Path()
        measure.getSegment(0f, measure.length * progress().coerceIn(0f, 1f), segment, true)
        drawPath(segment, accent, style = Stroke(line))
    }
}

@Composable
internal fun PiPImage(image: ImageBitmap, swapAnimated: Boolean = false) {
    if (swapAnimated) {
        Crossfade(image, Modifier.fillMaxSize(), animationSpec = tween(if (LocalReduceMotion.current) 180 else 220),
            label = "Ảnh ô nhỏ") { current ->
            Image(current, null, Modifier.fillMaxSize(), contentScale = ContentScale.Crop)
        }
    } else Image(image, null, Modifier.fillMaxSize(), contentScale = ContentScale.Crop)
}

@Composable
internal fun RearCameraBadge(modifier: Modifier = Modifier, compact: Boolean = false) {
    Box(modifier.size(if (compact) 16.dp else 24.dp).background(Sky.photoScrim.copy(alpha = .7f), CircleShape),
        contentAlignment = Alignment.Center) {
        Icon(painterResource(R.drawable.ic_mountains), null, Modifier.size(if (compact) 10.dp else 15.dp), Sky.onPhoto)
    }
}

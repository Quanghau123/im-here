package io.github.duong6003.imhere.ui

import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.PathEffect
import androidx.compose.ui.graphics.PathOperation
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.scale
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.dp
import kotlin.math.PI
import kotlin.math.atan2
import kotlin.math.cos
import kotlin.math.pow
import kotlin.math.sin

/** Canvas drawing and fixed seeds from iOS UI/Sky/SkyAtmosphereLayer.swift. */
internal class SkyAtmosphere(
    private val sky: Sky,
    hour: Double,
    streak: Int,
    private val showcase: Boolean,
    size: Size,
    density: Density,
) {
    private val celestial = celestialPoint(hour, sky.isDark).inCanvas(size)
    private val moon = if (sky.isDark && showcase) {
        moonPath(celestial, with(density) { 11.5.dp.toPx() })
    } else null
    private val constellation = if (sky.isDark && showcase) {
        constellationNodes.take(streak.coerceIn(0, 7)).map { it.inCanvas(size) }
    } else emptyList()
    private val constellationLine = if (constellation.size > 1) Path().apply {
        moveTo(constellation[0].x, constellation[0].y)
        for (i in 1 until constellation.size) lineTo(constellation[i].x, constellation[i].y)
    } else null
    private val constellationStroke = with(density) {
        val dash = PathEffect.dashPathEffect(floatArrayOf(2.dp.toPx(), 3.5.dp.toPx()))
        Stroke(1.dp.toPx(), cap = StrokeCap.Round, pathEffect = dash)
    }

    fun draw(scope: DrawScope, elapsed: Double, paused: Boolean) {
        if (sky.isDark) scope.drawNight(elapsed, paused) else scope.drawDaylight(elapsed, paused)
    }

    private fun DrawScope.drawDaylight(elapsed: Double, paused: Boolean) {
        val sun = celestial
        val pulse = if (paused) 1f else (0.96 + 0.06 * (0.5 + 0.5 * sin(elapsed * 0.52))).toFloat()
        halo(sun, size.minDimension * 0.42f * pulse, sky.sunCore.opacity(0.14f),
            sky.sunGlow.opacity(0.10f), sky.sunGlow.opacity(0f))
        if (showcase) {
            halo(sun, 18.dp.toPx(), sky.sunCore.opacity(0.45f), sky.sunGlow.opacity(0.16f), sky.sunGlow.opacity(0f))
        }

        for (cloud in clouds) {
            val drift = if (paused) 0.0 else elapsed * cloud.speed
            val x = (cloud.x + drift + 0.25).mod(1.5) - 0.25
            val point = Offset(x.toFloat() * size.width, cloud.y * size.height)
            val width = cloud.width * size.width
            val aspect = maxOf(0.2f, cloud.height * size.height / maxOf(1f, width))
            scale(1f, aspect, point) {
                halo(point, width / 2, sky.cloudTint.opacity(cloud.opacity),
                    sky.cloudTint.opacity(cloud.opacity * 0.45f), sky.cloudTint.opacity(0f))
            }
        }

        haze(0.96f, maxOf(size.width * 0.65f, 240.dp.toPx()), 0.55f)
        for (mote in motes) {
            val x = if (paused) 0f else sin(elapsed * mote.speed + mote.phase).toFloat() * 8.dp.toPx()
            val y = if (paused) 0f else cos(elapsed * mote.speed * 0.8 + mote.phase).toFloat() * 10.dp.toPx()
            val alpha = if (paused) 0.12f else (0.06 + 0.08 * (0.5 + 0.5 * sin(elapsed * mote.speed * 1.2 + mote.phase))).toFloat()
            val point = mote.point.inCanvas(size) + Offset(x, y)
            halo(point, mote.radius.dp.toPx() * 2.2f, sky.sunCore.opacity(alpha.coerceAtMost(0.14f)), sky.sunGlow.opacity(0f))
        }
    }

    private fun DrawScope.drawNight(elapsed: Double, paused: Boolean) {
        haze(0.94f, maxOf(size.width * 0.62f, 220.dp.toPx()), 0.5f)
        halo(celestial, 76.dp.toPx(), sky.moonGlow.opacity(0.14f), sky.moonGlow.opacity(0.05f), sky.moonGlow.opacity(0f))
        moon?.let { drawPath(it, sky.moonColor.opacity(0.88f)) }

        for (star in stars) {
            val twinkle = if (paused) 0.72 else 0.35 + 0.65 * (0.5 + 0.5 * sin(elapsed * star.freq + star.phase))
            val color = if (star.warm) sky.starWarmColor else sky.starColor
            drawCircle(color.opacity((0.05 + 0.09 * twinkle).toFloat().coerceAtMost(0.14f)),
                star.radius.dp.toPx(), star.point.inCanvas(size))
        }
        if (showcase) drawConstellation(elapsed, paused)
        if (!paused) drawShootingStar(elapsed)
    }

    private fun DrawScope.drawConstellation(elapsed: Double, paused: Boolean) {
        constellationLine?.let { drawPath(it, sky.starColor.opacity(0.14f), style = constellationStroke) }
        for (index in constellation.indices) {
            val point = constellation[index]
            val twinkle = if (paused) 0.85f else (0.6 + 0.4 * (0.5 + 0.5 * sin(elapsed * 1.1 + index * 0.9))).toFloat()
            val warm = index % 2 == 0
            halo(point, 5.5.dp.toPx(), sky.starWarmColor.opacity(0.14f * twinkle), Color.Transparent)
            val color = if (warm) sky.starWarmColor else sky.starColor
            drawCircle(color.opacity(0.72f * twinkle), if (warm) 2.dp.toPx() else 1.6.dp.toPx(), point)
        }
    }

    private fun DrawScope.drawShootingStar(elapsed: Double) {
        val progress = (elapsed.mod(45.0) - 41.5) / 0.75
        if (progress <= 0.0 || progress >= 1.0) return
        val eased = 1 - (1 - progress).pow(3)
        val travel = Offset(0.36f, 0.11f).inCanvas(size)
        val head = Offset(0.14f, 0.14f).inCanvas(size) + travel * eased.toFloat()
        val angle = atan2(travel.y, travel.x)
        val tail = head - Offset(cos(angle), sin(angle)) * 58.dp.toPx()
        val color = sky.shootingStarColor
        val gradient = Brush.linearGradient(
            listOf(color.opacity(0f), color.opacity(0.65f * sin(progress * PI).toFloat())), tail, head,
        )
        drawLine(gradient, tail, head, 1.6.dp.toPx(), StrokeCap.Round)
    }

    private fun DrawScope.haze(y: Float, radius: Float, height: Float) {
        val point = Offset(size.width * 0.5f, size.height * y)
        val gradient = Brush.radialGradient(listOf(sky.horizonGlow.opacity(0.12f), sky.horizonGlow.opacity(0f)), point, radius)
        drawOval(
            gradient, point - Offset(radius, radius * height), Size(radius * 2, radius * 2 * height),
        )
    }
}

private fun moonPath(center: Offset, radius: Float): Path {
    val disk = Path().apply { addOval(Rect(center, radius)) }
    val cutout = Path().apply {
        addOval(Rect(center + Offset(radius * 0.475f, -radius * 0.255f), radius * 0.925f))
    }
    return Path.combine(PathOperation.Difference, disk, cutout)
}

private fun celestialPoint(hour: Double, night: Boolean): Offset {
    val shiftedNightHour = if (hour >= 19) hour - 19 else hour + 5
    val progress = (if (night) shiftedNightHour / 10 else (hour - 5) / 14).coerceIn(0.0, 1.0)
    val arc = sin(progress * PI)
    return if (night) Offset((0.77 + progress * 0.12).toFloat(), (0.366 - arc * 0.016).toFloat())
    else Offset((0.14 + progress * 0.72).toFloat(), (0.22 - arc * 0.11).toFloat())
}

private fun Offset.inCanvas(size: Size) = Offset(x * size.width, y * size.height)

private fun DrawScope.halo(center: Offset, radius: Float, core: Color, outer: Color, edge: Color? = null) {
    val colors = if (edge == null) listOf(core, outer) else listOf(core, outer, edge)
    drawCircle(Brush.radialGradient(colors, center, radius), radius, center)
}

private data class CloudSeed(val x: Float, val y: Float, val width: Float, val height: Float, val speed: Float, val opacity: Float)
private data class MoteSeed(val point: Offset, val radius: Float, val phase: Float, val speed: Float)
private data class StarSeed(val point: Offset, val radius: Float, val phase: Float, val freq: Float, val warm: Boolean)

private val clouds = listOf(
    CloudSeed(0.12f, 0.24f, 0.76f, 0.10f, 0.0055f, 0.14f),
    CloudSeed(0.72f, 0.36f, 0.66f, 0.085f, -0.0042f, 0.13f),
    CloudSeed(0.34f, 0.58f, 0.58f, 0.075f, 0.0038f, 0.11f),
    CloudSeed(0.62f, 0.80f, 0.82f, 0.105f, -0.0048f, 0.12f),
)

private val motes = listOf(
    MoteSeed(Offset(0.09f, 0.21f), 2.4f, 0.3f, 0.55f),
    MoteSeed(Offset(0.22f, 0.33f), 2.0f, 1.4f, 0.45f),
    MoteSeed(Offset(0.80f, 0.30f), 2.8f, 2.1f, 0.60f),
    MoteSeed(Offset(0.89f, 0.37f), 1.9f, 3.0f, 0.50f),
    MoteSeed(Offset(0.11f, 0.48f), 2.3f, 0.8f, 0.48f),
    MoteSeed(Offset(0.87f, 0.55f), 2.4f, 4.1f, 0.58f),
    MoteSeed(Offset(0.13f, 0.68f), 2.0f, 2.6f, 0.42f),
    MoteSeed(Offset(0.83f, 0.74f), 2.6f, 5.0f, 0.52f),
    MoteSeed(Offset(0.32f, 0.80f), 1.9f, 1.9f, 0.46f),
    MoteSeed(Offset(0.68f, 0.82f), 2.3f, 3.8f, 0.54f),
    MoteSeed(Offset(0.47f, 0.36f), 1.8f, 4.7f, 0.44f),
    MoteSeed(Offset(0.60f, 0.78f), 2.0f, 0.5f, 0.49f),
)

private val stars = listOf(
    StarSeed(Offset(0.07f, 0.09f), 1.2f, 0.2f, 1.3f, false),
    StarSeed(Offset(0.19f, 0.12f), 0.9f, 1.1f, 1.6f, false),
    StarSeed(Offset(0.36f, 0.10f), 1.0f, 2.0f, 1.2f, true),
    StarSeed(Offset(0.54f, 0.08f), 1.2f, 3.1f, 1.5f, false),
    StarSeed(Offset(0.69f, 0.11f), 0.9f, 4.0f, 1.8f, false),
    StarSeed(Offset(0.81f, 0.15f), 1.3f, 0.7f, 1.1f, true),
    StarSeed(Offset(0.91f, 0.20f), 1.0f, 2.4f, 1.4f, false),
    StarSeed(Offset(0.11f, 0.21f), 0.9f, 3.5f, 1.7f, false),
    StarSeed(Offset(0.09f, 0.29f), 1.0f, 1.5f, 1.2f, false),
    StarSeed(Offset(0.92f, 0.28f), 1.2f, 4.8f, 1.5f, true),
    StarSeed(Offset(0.08f, 0.41f), 0.9f, 0.9f, 1.3f, false),
    StarSeed(Offset(0.91f, 0.44f), 1.2f, 2.8f, 1.6f, false),
    StarSeed(Offset(0.13f, 0.55f), 1.1f, 3.9f, 1.2f, true),
    StarSeed(Offset(0.88f, 0.59f), 0.9f, 1.7f, 1.4f, false),
    StarSeed(Offset(0.09f, 0.70f), 1.2f, 5.2f, 1.5f, false),
    StarSeed(Offset(0.90f, 0.72f), 1.0f, 0.4f, 1.8f, false),
    StarSeed(Offset(0.21f, 0.78f), 1.2f, 2.2f, 1.3f, true),
    StarSeed(Offset(0.78f, 0.79f), 1.1f, 4.3f, 1.2f, false),
    StarSeed(Offset(0.37f, 0.82f), 0.9f, 1.3f, 1.7f, false),
    StarSeed(Offset(0.63f, 0.83f), 1.0f, 3.4f, 1.4f, false),
    StarSeed(Offset(0.49f, 0.37f), 0.9f, 5.5f, 1.6f, false),
    StarSeed(Offset(0.74f, 0.39f), 1.0f, 2.9f, 1.1f, true),
    StarSeed(Offset(0.19f, 0.38f), 0.9f, 0.6f, 1.5f, false),
    StarSeed(Offset(0.73f, 0.19f), 1.0f, 4.5f, 1.3f, false),
)

private val constellationNodes = listOf(
    Offset(0.09f, 0.364f),
    Offset(0.19f, 0.348f),
    Offset(0.30f, 0.369f),
    Offset(0.41f, 0.350f),
    Offset(0.52f, 0.367f),
    Offset(0.62f, 0.351f),
    Offset(0.70f, 0.365f),
)


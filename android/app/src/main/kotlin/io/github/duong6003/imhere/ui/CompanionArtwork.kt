package io.github.duong6003.imhere.ui

import android.graphics.Matrix
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.asAndroidPath

/** Artwork from iOS UI/Shared/CompanionArtwork.swift, on the same 64 × 60 view box. */
internal class CompanionArtwork(
    private val kind: Companion,
    private val sky: Sky,
    private val mood: CompanionMood,
    private val hasCrown: Boolean,
    private val isPerched: Boolean,
) {
    private val dark get() = sky.isDark
    private val ink get() = sky.companionFeature
    val tilt get() = if (kind == Companion.Panda && mood == CompanionMood.Joy && !hasCrown) -11f else 0f

    fun draw(art: CompanionDrawing) {
        when (kind) {
            Companion.Sparrow -> sparrow(art)
            Companion.Cat -> cat(art)
            Companion.Panda -> panda(art)
            else -> Unit
        }
    }

    fun drawEyes(art: CompanionDrawing) {
        when (kind) {
            Companion.Sparrow -> sparrowEyes(art)
            Companion.Cat -> catEyes(art)
            Companion.Panda -> pandaEyes(art)
            else -> Unit
        }
    }

    private data class Beak(val halfWidth: Float, val y: Float, val top: Float, val bottom: Float)

    private fun color(day: Int, night: Int): Color = rgb(if (dark) night else day)

    private fun crown(art: CompanionDrawing, scale: Float = 1f, bottom: Float) {
        if (!hasCrown) return
        val crown = crownPath()
        val matrix = Matrix()
        matrix.setScale(scale, scale, 32f, 0f)
        matrix.postTranslate(0f, bottom - 13.5f * scale)
        crown.asAndroidPath().transform(matrix)
        art.fill(crown, Sky.companionCrownFill, stroke = Sky.companionCrownStroke, width = 1.2f)
    }

    private fun sparrow(art: CompanionDrawing) {
        val top = if (sky == Sky.Dusk) rgb(0xFFF5F8) else color(0xFFF2F6, 0xFFEBF1)
        val bottom = color(0xF3AAC2, 0xE49AB4)
        val rim = if (sky == Sky.Dusk) {
            rgb(0xA63D63).opacity(0.46f)
        } else {
            color(0xB54A70, 0xFFDCE8).opacity(if (dark) 0.50f else 0.40f)
        }
        val wingAngle: Float = when (mood) {
            CompanionMood.Waiting -> 0f
            CompanionMood.Happy -> 12f
            CompanionMood.Joy -> 30f
            CompanionMood.Sleeping -> -5f
        }
        val wing = figure(Offset(14.8f, 32.8f)) {
            cubic(Offset(10.6f, 42.2f), Offset(10f, 34f), Offset(8.6f, 38.8f))
            cubic(Offset(16f, 40.5f), Offset(12.2f, 44.5f), Offset(15.6f, 43.4f))
        }.rotated(wingAngle, pivot = Offset(14.8f, 34f))
        for (shape in listOf(wing, wing.mirrored)) {
            art.gradient(shape, color(0xFAD1DF, 0xF4BED1), color(0xE892B0, 0xD67E9E), stroke = rim, width = 1.4f)
        }

        var body = figure(Offset(13.5f, 35.8f)) {
            cubic(Offset(32f, 16.5f), Offset(13.5f, 23.8f), Offset(21.5f, 16.5f))
            cubic(Offset(50.5f, 35.8f), Offset(42.5f, 16.5f), Offset(50.5f, 23.8f))
            cubic(Offset(32f, 51.8f), Offset(50.5f, 45.8f), Offset(42.8f, 51.8f))
            cubic(Offset(13.5f, 35.8f), Offset(21.2f, 51.8f), Offset(13.5f, 45.8f))
        }
        if (!hasCrown) {
            val tuft = figure(Offset(28.6f, 17.5f)) {
                cubic(Offset(34.2f, 9.4f), Offset(28.4f, 12f), Offset(31.4f, 8.6f))
                cubic(Offset(34.4f, 14.2f), Offset(35.5f, 9.8f), Offset(35f, 12.4f))
                cubic(Offset(39.2f, 13.2f), Offset(36.2f, 12.2f), Offset(38.6f, 11.8f))
                cubic(Offset(35.8f, 18f), Offset(39.8f, 14.6f), Offset(37.8f, 17.2f))
            }
            body = body.union(tuft)
        }
        crown(art, bottom = 17.1f)
        art.gradient(body, top, bottom, stroke = rim, width = 1.5f)
        art.fill(oval(32f, 43.5f, 21.6f, 13f), color(0xFFFFFF, 0xFFF5F8).opacity(if (dark) 0.28f else 0.46f))
        for (x in listOf(18.8f, 45.2f)) {
            art.fill(oval(x, 35.8f, 6.4f, 3.8f), color(0xE86688, 0xFF8AA8).opacity(if (dark) 0.44f else 0.36f))
        }

        val beakRim = color(0xB55718, 0xB85C1C).opacity(0.55f)
        val lip = when (mood) {
            CompanionMood.Waiting -> Beak(3f, 34.4f, 32.6f, 37.6f)
            CompanionMood.Happy -> Beak(3.4f, 34.2f, 32f, 37.8f)
            CompanionMood.Joy -> Beak(3.3f, 34.2f, 31.4f, 35f)
            CompanionMood.Sleeping -> Beak(2.3f, 34.8f, 33.4f, 37f)
        }
        if (mood == CompanionMood.Joy) {
            art.fill(lens(halfWidth = 3f, y = 34.2f, top = 31.8f, bottom = 38.8f), color(0xA83E32, 0x9C382C))
        }
        art.gradient(
            lens(halfWidth = lip.halfWidth, y = lip.y, top = lip.top, bottom = lip.bottom),
            color(0xFFB85C, 0xFFC470), color(0xEC8436, 0xF59546), stroke = beakRim, width = 1f
        )
        if (mood == CompanionMood.Happy) {
            art.stroke(arc(Offset(29.6f, 34.5f), Offset(34.4f, 34.5f), Offset(32f, 35.8f)), beakRim, 0.9f)
        }
        if (isPerched) {
            for (x in listOf(19f, 45f)) {
                art.fill(oval(x, 49.5f, 12.4f, 8f), top, stroke = rim, width = 1.3f)
            }
        }
    }

    private fun sparrowEyes(art: CompanionDrawing) {
        for (x in listOf(23.8f, 40.2f)) {
            when (mood) {
                CompanionMood.Waiting, CompanionMood.Happy -> {
                    art.fill(oval(x, 31f, 5.2f, 5.2f), ink)
                    art.fill(oval(x + 0.9f, 30f, 1.8f, 1.8f), Sky.companionEyeHighlight)
                }
                CompanionMood.Joy -> {
                    art.stroke(arc(Offset(x - 3f, 32f), Offset(x + 3f, 32f), Offset(x, 28.4f)), ink, 2.5f)
                }
                CompanionMood.Sleeping -> {
                    art.stroke(arc(Offset(x - 3f, 31f), Offset(x + 3f, 31f), Offset(x, 34.2f)), ink, 2.2f)
                }
            }
        }
    }

    private val catWhite: Color get() = color(0xFFFDF8, 0xFFFBF2)

    private fun cat(art: CompanionDrawing) {
        val top = color(0xFFD699, 0xF7C47E)
        val bottom = color(0xF08A3C, 0xD97A34)
        val rim = color(0x9E4710, 0xFFE2B8).opacity(if (dark) 0.54f else 0.48f)
        val stripe = color(0xC95D18, 0x9E4412).opacity(if (dark) 0.68f else 0.72f)
        val tailAngle: Float = when (mood) {
            CompanionMood.Waiting -> 2f
            CompanionMood.Happy -> -10f
            CompanionMood.Joy -> -20f
            CompanionMood.Sleeping -> 22f
        }
        val tail = figure(Offset(48f, 46.2f)) {
            cubic(Offset(57.8f, 38.2f), Offset(53.6f, 46.8f), Offset(58.2f, 43.2f))
            cubic(Offset(53.3f, 36.3f), Offset(57.5f, 34.9f), Offset(54.4f, 34.1f))
            cubic(Offset(53.5f, 41.3f), Offset(52.5f, 38f), Offset(54.2f, 39.4f))
            cubic(Offset(48f, 42.4f), Offset(52.8f, 43f), Offset(50.4f, 43.2f))
        }.rotated(tailAngle, pivot = Offset(49f, 44.5f))
        art.gradient(tail, top, bottom, stroke = rim, width = 1.35f)
        art.stroke(arc(Offset(54.1f, 36.7f), Offset(57f, 38.6f), Offset(56f, 37.3f)).rotated(tailAngle, pivot = Offset(49f, 44.5f)), stripe, 1.65f)

        val body = figure(Offset(12f, 37.5f)) {
            cubic(Offset(32f, 19.2f), Offset(12f, 26.2f), Offset(20.5f, 19.2f))
            cubic(Offset(52f, 37.5f), Offset(43.5f, 19.2f), Offset(52f, 26.2f))
            cubic(Offset(32f, 52f), Offset(52f, 47f), Offset(43.5f, 52f))
            cubic(Offset(12f, 37.5f), Offset(20.5f, 52f), Offset(12f, 47f))
        }
        val ear = figure(Offset(14f, 29.2f)) {
            quad(Offset(16.2f, 11.8f), Offset(13.4f, 17f))
            quad(Offset(20.6f, 11f), Offset(17.8f, 9f))
            quad(Offset(27.6f, 20.4f), Offset(25f, 14.2f))
        }
        val innerEar = figure(Offset(16.5f, 24.4f)) {
            quad(Offset(18.2f, 14.2f), Offset(16.5f, 17.2f))
            quad(Offset(20.6f, 14.1f), Offset(19.1f, 12.9f))
            quad(Offset(24.5f, 19.8f), Offset(23.1f, 16f))
        }
        crown(art, scale = 0.8f, bottom = 19.9f)
        art.gradient(body.union(ear).union(ear.mirrored), top, bottom, stroke = rim, width = 1.5f)
        for (shape in listOf(innerEar, innerEar.mirrored)) {
            art.fill(shape, color(0xF4937A, 0xE8898A).opacity(if (dark) 0.55f else 0.62f))
        }
        val sideStripe = line(Offset(27.6f, 20.9f), Offset(28.5f, 23.6f))
        art.stroke(line(Offset(32f, 20.1f), Offset(32f, 23.7f)), stripe, 2f)
        art.stroke(sideStripe, stripe, 1.75f)
        art.stroke(sideStripe.mirrored, stripe, 1.75f)
        art.fill(oval(32f, 40f, 20.8f, 11.4f), color(0xFFF6E6, 0xFFF0D6).opacity(if (dark) 0.78f else 0.84f))
        for (x in listOf(17.6f, 46.4f)) {
            art.fill(oval(x, 37.4f, 6.6f, 3.8f), color(0xE85A3C, 0xFF8C82).opacity(if (dark) 0.42f else 0.32f))
        }
        art.fill(lens(halfWidth = 1.4f, y = 35.6f, top = 35.2f, bottom = 37.3f), color(0x8A3B24, 0x702E1E))
        catMouth(art)
        if (isPerched) {
            for (x in listOf(19f, 45f)) {
                art.fill(oval(x, 49.5f, 12.4f, 8f), top, stroke = rim, width = 1.3f)
            }
        }
    }

    private fun catMouth(art: CompanionDrawing) {
        when (mood) {
            CompanionMood.Waiting -> {
                art.stroke(arc(Offset(28.4f, 39.8f), Offset(35.6f, 38.8f), Offset(32.2f, 40.2f)), ink, 1.95f)
            }
            CompanionMood.Happy -> {
                art.fill(figure(Offset(33.9f, 38.9f)) {
                    lineTo(35.8f, 38.6f)
                    lineTo(35f, 41.3f)
                }, catWhite, stroke = ink, width = 0.95f)
                art.stroke(figure(Offset(27f, 38.5f), closed = false) {
                    quad(Offset(32f, 38.3f), Offset(29.5f, 41f))
                    quad(Offset(37f, 38.5f), Offset(34.5f, 41f))
                }, ink, 1.95f)
            }
            CompanionMood.Joy -> {
                art.fill(figure(Offset(33.8f, 39.4f)) {
                    lineTo(35.7f, 38.4f)
                    lineTo(35.2f, 41.3f)
                }, catWhite, stroke = ink, width = 0.95f)
                art.stroke(arc(Offset(27.6f, 40f), Offset(38.2f, 36.8f), Offset(33f, 40.6f)), ink, 2.15f)
                art.stroke(arc(Offset(37.6f, 35.9f), Offset(38.1f, 38.1f), Offset(38.7f, 36.8f)), ink, 1.5f)
            }
            CompanionMood.Sleeping -> {
                art.fill(figure(Offset(30.6f, 38.9f)) {
                    cubic(Offset(34.2f, 38.9f), Offset(30.5f, 42.6f), Offset(34.3f, 42.6f))
                }, color(0xF07A86, 0xEB7E8E), stroke = ink, width = 1.15f)
                art.stroke(figure(Offset(29f, 38.8f), closed = false) {
                    quad(Offset(32f, 38.5f), Offset(30.5f, 40.1f))
                    quad(Offset(35f, 38.8f), Offset(33.5f, 40.1f))
                }, ink, 1.85f)
            }
        }
    }

    private fun catEyes(art: CompanionDrawing) {
        when (mood) {
            CompanionMood.Waiting -> {
                for (x in listOf(23.2f, 40.8f)) {
                    art.clipped(rect(x - 5f, 29.8f, 10f, 8f)) {
                        art.fill(oval(x, 32.2f, 7.6f, 5.8f), catWhite, stroke = ink, width = 0.9f)
                        art.fill(oval(x + 1.8f, 32.4f, 3.9f, 3.9f), ink)
                        art.fill(oval(x + 2.4f, 31.6f, 1.3f, 1.3f), Sky.companionEyeHighlight)
                    }
                }
                val lid = line(Offset(19f, 29.8f), Offset(27.3f, 30.1f))
                art.stroke(lid, ink, 2f)
                art.stroke(lid.mirrored, ink, 2f)
            }
            CompanionMood.Happy -> {
                for (x in listOf(23.4f, 40.6f)) {
                    art.fill(oval(x, 32.4f, 5.5f, 5.5f), ink)
                    art.fill(oval(x + 0.9f, 31.4f, 1.9f, 1.9f), Sky.companionEyeHighlight)
                }
                art.stroke(arc(Offset(20.6f, 28.1f), Offset(26f, 28.4f), Offset(23.4f, 27.5f)), ink, 1.45f)
                art.stroke(arc(Offset(38f, 28.3f), Offset(43.4f, 27.5f), Offset(40.8f, 27f)), ink, 1.45f)
            }
            CompanionMood.Joy -> {
                val lid = arc(Offset(19.2f, 31.3f), Offset(27.4f, 32.1f), Offset(23.4f, 30.1f))
                val underLid = figure(Offset(19.2f, 31.3f)) {
                    quad(Offset(27.4f, 32.1f), Offset(23.4f, 30.1f))
                    lineTo(27.4f, 36f)
                    lineTo(19.2f, 36f)
                }
                for ((x, mask) in listOf(23.4f to underLid, 40.6f to underLid.mirrored)) {
                    art.clipped(mask) {
                        art.fill(oval(x, 32.5f, 6.8f, 4.4f), catWhite)
                        art.fill(oval(x + 0.8f, 32.8f, 3.5f, 3.5f), ink)
                        art.fill(oval(x + 1.4f, 32.2f, 1.1f, 1.1f), Sky.companionEyeHighlight)
                    }
                }
                art.stroke(lid, ink, 2.2f)
                art.stroke(lid.mirrored, ink, 2.2f)
                art.stroke(arc(Offset(19.8f, 28.5f), Offset(26.6f, 29.3f), Offset(23.2f, 28.7f)), ink, 1.6f)
                art.stroke(arc(Offset(37.8f, 28.4f), Offset(44.6f, 27.2f), Offset(41.2f, 26.4f)), ink, 1.7f)
            }
            CompanionMood.Sleeping -> {
                for (x in listOf(23.5f, 40.5f)) {
                    art.stroke(arc(Offset(x - 3.3f, 32.2f), Offset(x + 3.3f, 32.2f), Offset(x, 35.4f)), ink, 2.2f)
                }
            }
        }
    }

    private val pandaWhite: Color get() = rgb(0xFFFDF7)

    private fun panda(art: CompanionDrawing) {
        val sleeping = mood == CompanionMood.Sleeping
        val top = color(0xFFF9EE, 0xF5EEE2)
        val bottom = color(0xE5DAC6, 0xD4CBBE)
        val patchTop = color(0x524B5A, 0x64607C)
        val patchBottom = color(0x3B3544, 0x4B4763)
        val rim = color(0x4A4250, 0xF4EEFF).opacity(if (dark) 0.56f else 0.48f)
        val limbRim = color(0x3B3544, 0xF4EEFF).opacity(if (dark) 0.46f else 0.40f)

        fun limb(x: Float, y: Float, width: Float, height: Float, angle: Float) {
            val shape = oval(x, y, width, height).rotated(angle, pivot = Offset(x, y))
            art.gradient(shape, patchTop, patchBottom, stroke = limbRim, width = 1.25f)
        }

        when (mood) {
            CompanionMood.Waiting -> Unit
            CompanionMood.Happy -> {
                limb(52.6f, 37f, 11.2f, 6.8f, angle = -32f)
            }
            CompanionMood.Joy -> {
                limb(9.4f, 33.8f, 11.6f, 6.8f, angle = 40f)
                limb(54.6f, 33.8f, 11.6f, 6.8f, angle = -40f)
            }
            CompanionMood.Sleeping -> {
                limb(12.2f, 49.2f, 9.2f, 6.4f, angle = -14f)
                limb(51.8f, 49.2f, 9.2f, 6.4f, angle = 14f)
            }
        }

        val body = if (sleeping) figure(Offset(8.5f, 39.5f)) {
            cubic(Offset(32f, 23f), Offset(8.5f, 28.5f), Offset(17.5f, 23f))
            cubic(Offset(55.5f, 39.5f), Offset(46.5f, 23f), Offset(55.5f, 28.5f))
            cubic(Offset(32f, 52.5f), Offset(55.5f, 48.2f), Offset(46.5f, 52.5f))
            cubic(Offset(8.5f, 39.5f), Offset(17.5f, 52.5f), Offset(8.5f, 48.2f))
        } else figure(Offset(11.5f, 37f)) {
            cubic(Offset(32f, 17.6f), Offset(11.5f, 24.8f), Offset(20.2f, 17.6f))
            cubic(Offset(52.5f, 37f), Offset(43.8f, 17.6f), Offset(52.5f, 24.8f))
            cubic(Offset(32f, 52f), Offset(52.5f, 47f), Offset(44.2f, 52f))
            cubic(Offset(11.5f, 37f), Offset(19.8f, 52f), Offset(11.5f, 47f))
        }
        val ear = if (sleeping) oval(16.4f, 24.8f, 11.4f, 11.4f) else oval(17.2f, 18.8f, 12.2f, 12.2f)
        crown(art, scale = 0.82f, bottom = 18.3f)
        art.gradient(ear, patchTop, patchBottom)
        art.gradient(ear.mirrored, patchTop, patchBottom)
        art.gradient(body, top, bottom)
        art.stroke(body.union(ear).union(ear.mirrored), rim, if (dark) 1.55f else 1.5f)

        art.fill(oval(32f, if (sleeping) 46.2f else 44.8f, if (sleeping) 26.4f else 22.4f, 11.2f),
                 color(0xFFFDF8, 0xFFFBF2).opacity(if (dark) 0.28f else 0.50f))
        val blushX: Float = if (sleeping) 16.4f else 16.8f
        for (x in listOf(blushX, 64f - blushX)) {
            art.fill(oval(x, if (sleeping) 39.6f else 37.4f, if (sleeping) 6f else 5.8f, 3.4f),
                     color(0xF07E84, 0xFF98AF).opacity(if (dark) 0.46f else 0.38f))
        }
        val patch: Path
        if (sleeping) {
            patch = oval(23.4f, 34.8f, 8.4f, 6.4f).rotated(-14f, pivot = Offset(23.4f, 34.8f))
        } else {
            patch = oval(23.2f, 31.6f, 8.8f, 7.1f).rotated(-15f, pivot = Offset(23.2f, 31.6f))
        }
        art.gradient(patch, patchTop, patchBottom)
        art.gradient(patch.mirrored, patchTop, patchBottom)

        art.fill(oval(32f, if (sleeping) 37.6f else 35.3f, if (sleeping) 4.6f else 4.8f, if (sleeping) 2.9f else 3f), ink)
        when (mood) {
            CompanionMood.Waiting -> {
                art.stroke(arc(Offset(29.6f, 39.4f), Offset(34.4f, 39.4f), Offset(32f, 38.6f)), ink, 1.9f)
            }
            CompanionMood.Happy -> {
                art.stroke(arc(Offset(28.6f, 38.4f), Offset(35.4f, 38.4f), Offset(32f, 42f)), ink, 2f)
            }
            CompanionMood.Joy -> {
                art.fill(figure(Offset(28.4f, 38.4f)) {
                    quad(Offset(35.6f, 38.4f), Offset(32f, 44f))
                }, color(0xE87A82, 0xEB848E), stroke = ink, width = 1.6f)
                limb(21.2f, 50.8f, 9.6f, 6.6f, angle = -18f)
                limb(42.8f, 50.8f, 9.6f, 6.6f, angle = 18f)
                for (x in listOf(21.2f, 42.8f)) {
                    art.fill(oval(x, 51.2f, 3.8f, 2.6f), top.opacity(if (dark) 0.72f else 0.75f))
                }
            }
            CompanionMood.Sleeping -> {
                art.fill(oval(32f, 40.6f, 3.2f, 2.5f), ink.opacity(0.78f))
                art.stroke(arc(Offset(26.2f, 48.2f), Offset(37.8f, 48.2f), Offset(32f, 50.4f)), color(0x4A4250, 0x4A425C).opacity(0.3f), 1.15f)
                limb(22f, 45.8f, 13.6f, 6.4f, angle = 14f)
                limb(42f, 45.8f, 13.6f, 6.4f, angle = -14f)
                art.fill(oval(36.8f, 40.3f, 5.5f, 5.5f), color(0xC4E4FF, 0xD8EEFF).opacity(if (dark) 0.68f else 0.72f),
                         stroke = color(0x6EA5D7, 0xFFFFFF).opacity(if (dark) 0.85f else 0.65f), width = 0.9f)
                art.fill(oval(37.7f, 39.3f, 1.6f, 1.6f), Color.White.opacity(0.95f))
            }
        }

        if (isPerched) {
            limb(19f, 49.5f, 12.4f, 8f, angle = 0f)
            limb(45f, 49.5f, 12.4f, 8f, angle = 0f)
        } else if (mood == CompanionMood.Waiting || mood == CompanionMood.Happy) {
            limb(17f, 45.6f, 10.4f, 6.2f, angle = 24f)
            if (mood == CompanionMood.Waiting) {
                limb(47f, 45.6f, 10.4f, 6.2f, angle = -24f)
            }
        }
    }

    private fun pandaEyes(art: CompanionDrawing) {
        for (x in listOf(23.4f, 40.6f)) {
            when (mood) {
                CompanionMood.Waiting -> {
                    art.clipped(rect(x - 4f, 31f, 8f, 5f)) {
                        art.fill(oval(x, 31.5f, 4.7f, 4.7f), pandaWhite)
                        art.fill(oval(x - 0.2f, 32.2f, 2.5f, 2.5f), ink)
                    }
                    art.stroke(line(Offset(x - 2.8f, 31f), Offset(x + 2.8f, 31f)), ink, 1.3f)
                }
                CompanionMood.Happy -> {
                    art.fill(oval(x, 31.5f, 4.3f, 4.3f), pandaWhite)
                    art.fill(oval(x + 0.2f, 31.6f, 3.24f, 3.24f), ink)
                    art.fill(oval(x + 0.9f, 30.8f, 1.44f, 1.44f), Sky.companionEyeHighlight)
                }
                CompanionMood.Joy -> {
                    art.stroke(arc(Offset(x - 2.8f, 32.5f), Offset(x + 2.8f, 32.5f), Offset(x, 29.4f)), pandaWhite, 2.3f)
                }
                CompanionMood.Sleeping -> {
                    art.stroke(arc(Offset(x - 2.6f, 34.4f), Offset(x + 2.6f, 34.4f), Offset(x, 36.9f)), pandaWhite, 2.1f)
                }
            }
        }
    }
}


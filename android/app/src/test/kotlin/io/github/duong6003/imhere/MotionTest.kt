package io.github.duong6003.imhere

import androidx.compose.ui.geometry.Offset
import io.github.duong6003.imhere.core.PiPCorner
import io.github.duong6003.imhere.ui.VisualMotion
import io.github.duong6003.imhere.ui.companionHop
import io.github.duong6003.imhere.ui.numericValue
import io.github.duong6003.imhere.ui.springFraction
import io.github.duong6003.imhere.ui.visualMotion
import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Assertions.assertFalse
import org.junit.jupiter.api.Assertions.assertNull
import org.junit.jupiter.api.Assertions.assertTrue
import org.junit.jupiter.api.Test

class MotionTest {
    @Test
    fun `battery saver and inactive lifecycle only pause ambient motion`() {
        assertEquals(VisualMotion(false, false), visualMotion(1f, powerSave = false, active = true))
        assertEquals(VisualMotion(false, true), visualMotion(1f, powerSave = true, active = true))
        assertEquals(VisualMotion(false, true), visualMotion(.5f, powerSave = false, active = false))
        assertEquals(VisualMotion(true, true), visualMotion(0f, powerSave = false, active = true))
    }

    @Test
    fun `eight motes start at the card, arc upward, and end at the streak within 1050 ms`() {
        assertEquals(8, sunburstMotes.size)
        for (spec in sunburstMotes) {
            val width = 400f
            val height = 800f
            assertNull(spec.frame(spec.delay - 1f, width, height))
            val start = requireNotNull(spec.frame(spec.delay.toFloat(), width, height))
            val middle = requireNotNull(spec.frame(spec.delay + spec.duration * .5f, width, height))
            val end = requireNotNull(spec.frame((spec.delay + spec.duration).toFloat(), width, height))
            assertEquals(Offset(200f + spec.dx, height * .48f + spec.dy), start.center)
            assertEquals(Offset(width - 56, 26f), end.center)
            assertTrue(middle.center.y < start.center.y)
            assertTrue(middle.alpha > 0f)
            assertEquals(0f, end.alpha)
            assertNull(spec.frame(1050f, width, height))
        }
    }

    @Test
    fun `checkout deal and companion hop hit their keyframes`() {
        assertEquals(DealFrame(0f, 0f, 0f, 1f), checkoutDeal(0f))
        assertEquals(DealFrame(150f, -3f, 4f, .97f), checkoutDeal(250f))
        assertEquals(checkoutStack, checkoutDeal(700f))
        assertEquals(4f, companionHop(720f * .22f).y, .001f)
        assertEquals(-18f, companionHop(720f * .56f).y, .001f)
        assertEquals(.92f, companionHop(720f * .56f).scaleX, .001f)
        assertEquals(1.10f, companionHop(720f * .56f).scaleY, .001f)
        assertEquals(companionHop(0f), companionHop(720f))
        assertEquals(0f, springFraction(0f, .2f))
        assertEquals(1f, springFraction(1f, .2f))
    }

    @Test
    fun `rolled clocks compare hours and minutes`() {
        assertTrue(numericValue("8:59")!! < numericValue("9:00")!!)
        assertTrue(numericValue("9:01")!! > numericValue("9:00")!!)
        assertEquals(3, numericValue("3/22"))
        assertNull(numericValue("—"))
    }

    @Test
    fun `flip uses strict distance or velocity thresholds and clamps rotation`() {
        assertFalse(shouldFlip(100f, -600f, reduced = false))
        assertTrue(shouldFlip(-101f, 0f, reduced = false))
        assertTrue(shouldFlip(0f, 601f, reduced = false))
        assertFalse(shouldFlip(40f, -300f, reduced = true))
        assertTrue(shouldFlip(41f, 0f, reduced = true))
        assertTrue(shouldFlip(0f, -301f, reduced = true))
        assertEquals(5f, flipRotation(100f))
        assertEquals(-12f, flipRotation(-360f))
    }
    @Test
    fun `viewfinder snaps to all four corners and detail raises bottom left above its label`() {
        assertEquals(PiPCorner.topLeading, nearestPiPCorner(99f, 149f, 200f, 300f))
        assertEquals(PiPCorner.topTrailing, nearestPiPCorner(101f, 149f, 200f, 300f))
        assertEquals(PiPCorner.bottomLeading, nearestPiPCorner(99f, 151f, 200f, 300f))
        assertEquals(PiPCorner.bottomTrailing, nearestPiPCorner(101f, 151f, 200f, 300f))
        assertEquals(56, PiPSurface.Detail.bottomInset(PiPCorner.bottomLeading))
        assertEquals(14, PiPSurface.Detail.bottomInset(PiPCorner.bottomTrailing))
        assertEquals(54, PiPSurface.Film.bottomInset(PiPCorner.bottomTrailing))
    }
}

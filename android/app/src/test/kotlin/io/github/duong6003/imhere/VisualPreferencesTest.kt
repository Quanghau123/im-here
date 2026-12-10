package io.github.duong6003.imhere

import io.github.duong6003.imhere.ui.Companion
import io.github.duong6003.imhere.ui.Sky
import java.time.LocalTime
import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Test

class VisualPreferencesTest {
    @Test
    fun `saved names restore both selections and unknown names fall back independently`() {
        for (sky in Sky.Mode.entries) for (companion in Companion.entries) {
            assertEquals(VisualPreferences(sky, companion), VisualPreferences.fromNames(sky.name, companion.name))
        }
        assertEquals(VisualPreferences(), VisualPreferences.fromNames(null, null))
        assertEquals(VisualPreferences(Sky.Mode.Auto, Companion.Off), VisualPreferences.fromNames("unknown", "Off"))
        assertEquals(VisualPreferences(Sky.Mode.Night, Companion.Dom), VisualPreferences.fromNames("Night", "unknown"))
    }

    @Test
    fun `auto follows the clock and a fixed selection stays in its phase`() {
        val cases = listOf(7 to Sky.Dawn, 10 to Sky.Day, 18 to Sky.Dusk, 21 to Sky.Night)
        cases.forEach { (hour, phase) ->
            assertEquals(phase, Sky.resolve(Sky.Mode.Auto, LocalTime.of(hour, 0)).sky)
            assertEquals(Sky.Day, Sky.resolve(Sky.Mode.Day, LocalTime.of(hour, 0)).sky)
        }
    }
}

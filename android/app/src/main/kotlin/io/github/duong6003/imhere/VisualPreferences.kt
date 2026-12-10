package io.github.duong6003.imhere

import android.content.SharedPreferences
import io.github.duong6003.imhere.ui.Companion as Mascot
import io.github.duong6003.imhere.ui.Sky

internal data class VisualPreferences(val sky: Sky.Mode = Sky.Mode.Auto, val companion: Mascot = Mascot.Dom) {
    fun save(preferences: SharedPreferences) {
        preferences.edit().putString("sky", sky.name).putString("companion", companion.name).apply()
    }

    companion object {
        fun load(preferences: SharedPreferences): VisualPreferences = fromNames(
            preferences.getString("sky", null), preferences.getString("companion", null),
        )

        fun fromNames(sky: String?, companion: String?) = VisualPreferences(
            Sky.Mode.entries.firstOrNull { it.name == sky } ?: Sky.Mode.Auto,
            Mascot.entries.firstOrNull { it.name == companion } ?: Mascot.Dom,
        )
    }
}

package io.github.duong6003.imhere

import android.content.SharedPreferences
import io.github.duong6003.imhere.core.BackupPreferences
import io.github.duong6003.imhere.ui.Companion as Mascot
import io.github.duong6003.imhere.ui.Sky

internal data class VisualPreferences(val sky: Sky.Mode = Sky.Mode.Auto, val companion: Mascot = Mascot.Dom) {
    private fun edit(preferences: SharedPreferences) =
        preferences.edit().putString("sky", sky.name).putString("companion", companion.name)

    fun save(preferences: SharedPreferences) = edit(preferences).apply()

    fun saveRestored(preferences: SharedPreferences) {
        if (!edit(preferences).commit()) throw java.io.IOException("Cannot save restored visual preferences")
    }

    fun backup() = BackupPreferences(sky.name.lowercase(), companion.name.lowercase())

    companion object {
        fun fromBackup(backup: BackupPreferences) = VisualPreferences(
            Sky.Mode.entries.first { it.name.equals(backup.skyMode, ignoreCase = true) },
            Mascot.entries.first { it.name.equals(backup.companion, ignoreCase = true) },
        )

        fun load(preferences: SharedPreferences): VisualPreferences = fromNames(
            preferences.getString("sky", null), preferences.getString("companion", null),
        )

        fun fromNames(sky: String?, companion: String?) = VisualPreferences(
            Sky.Mode.entries.firstOrNull { it.name == sky } ?: Sky.Mode.Auto,
            Mascot.entries.firstOrNull { it.name == companion } ?: Mascot.Dom,
        )
    }
}

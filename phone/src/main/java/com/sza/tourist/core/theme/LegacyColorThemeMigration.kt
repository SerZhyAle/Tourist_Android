package com.sza.tourist.core.theme

import android.content.Context

/**
 * One-time migration from the legacy `appearance` SharedPreferences file (`theme` int:
 * 0 = system, 1 = light, 2 = dark) to [ColorThemePrefs] and the main `settings` preferences file.
 *
 * Kept outside [ColorThemePrefs] so the ported file stays identical to its FastMediaSorter source.
 */
object LegacyColorThemeMigration {
    internal const val LEGACY_PREFS_NAME = "appearance"
    internal const val LEGACY_KEY_THEME = "theme"
    private const val MIRROR_PREFS_NAME = "color_theme_prefs"
    private const val SETTINGS_PREFS_NAME = "settings"
    private const val KEY_COLOR_THEME = "color_theme"

    fun migrateIfNeeded(context: Context) {
        val appContext = context.applicationContext
        val legacyPrefs = appContext.getSharedPreferences(LEGACY_PREFS_NAME, Context.MODE_PRIVATE)
        if (!legacyPrefs.contains(LEGACY_KEY_THEME)) return

        val legacyIndex = legacyPrefs.getInt(LEGACY_KEY_THEME, 0)
        val migratedValue = indexToValue(legacyIndex)

        val mirrorPrefs = appContext.getSharedPreferences(MIRROR_PREFS_NAME, Context.MODE_PRIVATE)
        if (!mirrorPrefs.contains(KEY_COLOR_THEME)) {
            ColorThemePrefs.setMode(appContext, migratedValue)
        }

        val settingsPrefs = appContext.getSharedPreferences(SETTINGS_PREFS_NAME, Context.MODE_PRIVATE)
        if (!settingsPrefs.contains(KEY_COLOR_THEME)) {
            settingsPrefs.edit().putString(KEY_COLOR_THEME, migratedValue).apply()
        }

        legacyPrefs.edit().remove(LEGACY_KEY_THEME).apply()
    }

    internal fun indexToValue(index: Int): String = when (index) {
        1 -> "LIGHT"
        2 -> "DARK"
        else -> "AUTO"
    }
}

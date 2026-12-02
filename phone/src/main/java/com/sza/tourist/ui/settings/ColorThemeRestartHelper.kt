package com.sza.tourist.ui.settings

import android.app.Activity
import android.content.Context
import android.content.Intent
import com.sza.tourist.core.theme.ColorThemePrefs

/**
 * Maps the nine colour-theme entries in `@array/color_theme_options` and carries the restart
 * hand-off back to [SettingsActivity], matching FastMediaSorter's colour-theme selector semantics.
 */
object ColorThemeRestartHelper {
    private const val RESTART_STATE_PREFS = "restart_state"
    private const val PREF_RETURN_TO_SETTINGS = "return_to_settings"

    fun positionToValue(position: Int): String = when (position) {
        1 -> "LIGHT"
        2 -> "DARK"
        3 -> "DARK_GREEN"
        4 -> "DARK_BLUE"
        5 -> "DARK_RED"
        6 -> "LIGHT_GREEN"
        7 -> "LIGHT_BLUE"
        8 -> "LIGHT_RED"
        else -> "AUTO"
    }

    fun valueToPosition(value: String?): Int = when (ColorThemePrefs.normalizeValue(value)) {
        "LIGHT" -> 1
        "DARK" -> 2
        "DARK_GREEN" -> 3
        "DARK_BLUE" -> 4
        "DARK_RED" -> 5
        "LIGHT_GREEN" -> 6
        "LIGHT_BLUE" -> 7
        "LIGHT_RED" -> 8
        else -> 0
    }

    fun markReturnToSettings(context: Context) {
        context.applicationContext
            .getSharedPreferences(RESTART_STATE_PREFS, Context.MODE_PRIVATE)
            .edit()
            .putBoolean(PREF_RETURN_TO_SETTINGS, true)
            .apply()
    }

    fun consumeReturnToSettings(context: Context): Boolean {
        val prefs = context.applicationContext
            .getSharedPreferences(RESTART_STATE_PREFS, Context.MODE_PRIVATE)
        val value = prefs.getBoolean(PREF_RETURN_TO_SETTINGS, false)
        if (value) prefs.edit().remove(PREF_RETURN_TO_SETTINGS).apply()
        return value
    }

    /**
     * Relaunch the task from the launcher alias with a fresh activity stack so every Activity -
     * including `singleTop` [com.sza.tourist.ui.tourist.TouristInfoActivity] - recreates and
     * applies the new accent ThemeOverlay even when the night mode itself did not change.
     */
    fun restartApp(activity: Activity) {
        val intent = activity.packageManager.getLaunchIntentForPackage(activity.packageName) ?: return
        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK)
        activity.startActivity(intent)
        activity.finish()
    }
}

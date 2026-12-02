package com.sza.tourist.core.theme

import android.app.Application
import android.content.Context
import androidx.appcompat.app.AppCompatDelegate
import com.sza.tourist.ui.settings.ColorThemeRestartHelper
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
// Robolectric maxSdkVersion=34; targetSdkVersion=36 needs an explicit pin. A plain Application, not TouristApplication:
// its start-up collectors load the settings store off the main thread and write its theme into the mirror these tests
// set, a race that failed them at random (pre-flight 2.61.2021.255, TOURST-0094).
@Config(sdk = [34], application = Application::class)
class ColorThemePrefsTest {

    private val application: Application = RuntimeEnvironment.getApplication()

    @Test
    fun `normalizeValue accepts all nine values case-insensitively and falls back to AUTO`() {
        val allNine = listOf(
            "AUTO",
            "LIGHT",
            "DARK",
            "DARK_GREEN",
            "DARK_BLUE",
            "DARK_RED",
            "LIGHT_GREEN",
            "LIGHT_BLUE",
            "LIGHT_RED",
        )
        allNine.forEach { expected ->
            assertEquals(expected, ColorThemePrefs.normalizeValue(expected))
            assertEquals(expected, ColorThemePrefs.normalizeValue("  ${expected.lowercase()}  "))
        }
        assertEquals("AUTO", ColorThemePrefs.normalizeValue(null))
        assertEquals("AUTO", ColorThemePrefs.normalizeValue(""))
        assertEquals("AUTO", ColorThemePrefs.normalizeValue("SEPIA"))
    }

    @Test
    fun `toNightMode maps each theme to its fixed night mode`() {
        assertEquals(AppCompatDelegate.MODE_NIGHT_FOLLOW_SYSTEM, ColorThemePrefs.toNightMode("AUTO"))
        assertEquals(AppCompatDelegate.MODE_NIGHT_FOLLOW_SYSTEM, ColorThemePrefs.toNightMode("UNKNOWN"))
        listOf("LIGHT", "LIGHT_GREEN", "LIGHT_BLUE", "LIGHT_RED").forEach { mode ->
            assertEquals(AppCompatDelegate.MODE_NIGHT_NO, ColorThemePrefs.toNightMode(mode))
        }
        listOf("DARK", "DARK_GREEN", "DARK_BLUE", "DARK_RED").forEach { mode ->
            assertEquals(AppCompatDelegate.MODE_NIGHT_YES, ColorThemePrefs.toNightMode(mode))
        }
    }

    @Test
    fun `setMode getMode applySavedMode and reset keep mirror normalized`() {
        ColorThemePrefs.setMode(application, "dark_red")
        assertEquals("DARK_RED", ColorThemePrefs.getMode(application))

        ColorThemePrefs.applySavedMode(application)
        assertEquals(AppCompatDelegate.MODE_NIGHT_YES, AppCompatDelegate.getDefaultNightMode())

        application.getSharedPreferences("color_theme_prefs", Context.MODE_PRIVATE)
            .edit()
            .putString("color_theme", "INVALID_THEME")
            .apply()
        assertEquals("AUTO", ColorThemePrefs.getMode(application))
        ColorThemePrefs.applySavedMode(application)
        assertEquals(AppCompatDelegate.MODE_NIGHT_FOLLOW_SYSTEM, AppCompatDelegate.getDefaultNightMode())

        ColorThemePrefs.setMode(application, "LIGHT_GREEN")
        ColorThemePrefs.reset(application)
        assertEquals("AUTO", ColorThemePrefs.getMode(application))
        assertEquals(AppCompatDelegate.MODE_NIGHT_FOLLOW_SYSTEM, AppCompatDelegate.getDefaultNightMode())
    }

    @Test
    fun `LegacyColorThemeMigration preserves installed Auto Light and Dark once`() {
        val cases = listOf(0 to "AUTO", 1 to "LIGHT", 2 to "DARK", 99 to "AUTO")
        for ((legacyIndex, expected) in cases) {
            application.getSharedPreferences("appearance", Context.MODE_PRIVATE).edit().clear().apply()
            application.getSharedPreferences("color_theme_prefs", Context.MODE_PRIVATE).edit().clear().apply()
            application.getSharedPreferences("settings", Context.MODE_PRIVATE).edit().clear().apply()

            application.getSharedPreferences("appearance", Context.MODE_PRIVATE)
                .edit()
                .putInt("theme", legacyIndex)
                .apply()

            LegacyColorThemeMigration.migrateIfNeeded(application)

            assertEquals(expected, ColorThemePrefs.getMode(application))
            assertEquals(
                expected,
                application.getSharedPreferences("settings", Context.MODE_PRIVATE).getString("color_theme", null),
            )
            assertFalse(
                application.getSharedPreferences("appearance", Context.MODE_PRIVATE).contains("theme"),
            )
        }
    }

    @Test
    fun `LegacyColorThemeMigration does not overwrite an already-saved color theme`() {
        ColorThemePrefs.setMode(application, "DARK_BLUE")
        application.getSharedPreferences("settings", Context.MODE_PRIVATE)
            .edit()
            .putString("color_theme", "DARK_BLUE")
            .apply()
        application.getSharedPreferences("appearance", Context.MODE_PRIVATE)
            .edit()
            .putInt("theme", 1)
            .apply()

        LegacyColorThemeMigration.migrateIfNeeded(application)

        assertEquals("DARK_BLUE", ColorThemePrefs.getMode(application))
        assertEquals(
            "DARK_BLUE",
            application.getSharedPreferences("settings", Context.MODE_PRIVATE).getString("color_theme", null),
        )
    }

    @Test
    fun `ColorThemeRestartHelper maps all nine positions and consumes return-to-settings once`() {
        for (position in 0..8) {
            val value = ColorThemeRestartHelper.positionToValue(position)
            assertEquals(position, ColorThemeRestartHelper.valueToPosition(value))
        }
        assertEquals("AUTO", ColorThemeRestartHelper.positionToValue(99))
        assertEquals(0, ColorThemeRestartHelper.valueToPosition("UNKNOWN"))

        assertFalse(ColorThemeRestartHelper.consumeReturnToSettings(application))
        ColorThemeRestartHelper.markReturnToSettings(application)
        assertTrue(ColorThemeRestartHelper.consumeReturnToSettings(application))
        assertFalse(ColorThemeRestartHelper.consumeReturnToSettings(application))
    }
}

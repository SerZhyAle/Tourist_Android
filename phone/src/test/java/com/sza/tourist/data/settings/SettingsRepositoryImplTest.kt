package com.sza.tourist.data.settings

import android.app.Application
import android.content.Context
import com.sza.tourist.core.theme.ColorThemePrefs
import com.sza.tourist.domain.model.AppSettings
import com.sza.tourist.domain.model.PowerSavingTrigger
import com.sza.tourist.domain.model.UnitSystem
import com.sza.tourist.domain.model.sos.SosMode
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.launch
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config

/**
 * The write side of the settings store arrives with the lights (S0005): the two new keys persist
 * under FastMediaSorter's names, and an edit never loses another field.
 */
@OptIn(ExperimentalCoroutinesApi::class)
@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34]) // Robolectric maxSdkVersion=34; targetSdkVersion=36 needs an explicit pin.
class SettingsRepositoryImplTest {

    private val application: Application = RuntimeEnvironment.getApplication()

    @Test
    fun `an empty store hands back every default`() = runTest {
        val repository = SettingsRepositoryImpl(application)

        val settings = repository.getSettings().first()

        assertEquals(UnitSystem.DEFAULT, settings.unitSystem)
        assertTrue(settings.preventSleep)
        assertEquals(AppSettings.DEFAULT_COLOR_THEME, settings.colorTheme)
        assertEquals(AppSettings.FRONT_FLASHLIGHT_DEFAULT_COLOR, settings.frontFlashlightColor)
        assertFalse(settings.flashlightShortcutNotificationEnabled)
        assertEquals(SosMode.ALL, settings.sosMode)
        assertEquals(AppSettings.STOPWATCH_DEFAULT_PARTICIPANTS, settings.stopwatchParticipantCount)
        assertFalse(settings.stopwatchMusicEnabled)
        assertEquals("", settings.stopwatchMusicUri)
        assertTrue(settings.stopwatchVolumeKeysControl)
        assertFalse(settings.disableAnimations)
        assertEquals(PowerSavingTrigger.DEFAULT, settings.powerSavingTrigger)
    }

    @Test
    fun `an edit persists under the source's key names and survives the process`() = runTest {
        SettingsRepositoryImpl(application).updateSettings {
            it.copy(
                unitSystem = UnitSystem.IMPERIAL,
                colorTheme = "DARK_BLUE",
                frontFlashlightColor = 0xFF2196F3.toInt(),
                flashlightShortcutNotificationEnabled = true,
                sosMode = SosMode.LIGHT_ONLY,
                stopwatchParticipantCount = 4,
                stopwatchMusicEnabled = true,
                stopwatchMusicUri = "content://media/external/audio/media/42",
                stopwatchVolumeKeysControl = false,
                disableAnimations = true,
                powerSavingTrigger = PowerSavingTrigger.BELOW_10,
            )
        }

        val reread = SettingsRepositoryImpl(application).getSettings().first()

        assertEquals(UnitSystem.IMPERIAL, reread.unitSystem)
        assertEquals("DARK_BLUE", reread.colorTheme)
        assertEquals("DARK_BLUE", ColorThemePrefs.getMode(application))
        assertEquals(0xFF2196F3.toInt(), reread.frontFlashlightColor)
        assertTrue(reread.flashlightShortcutNotificationEnabled)
        assertEquals(SosMode.LIGHT_ONLY, reread.sosMode)
        assertEquals(4, reread.stopwatchParticipantCount)
        assertTrue(reread.stopwatchMusicEnabled)
        assertEquals("content://media/external/audio/media/42", reread.stopwatchMusicUri)
        assertFalse(reread.stopwatchVolumeKeysControl)
        assertTrue(reread.disableAnimations)
        assertEquals(PowerSavingTrigger.BELOW_10, reread.powerSavingTrigger)
    }

    @Test
    fun `an edit never loses a field it did not touch`() = runTest {
        val repository = SettingsRepositoryImpl(application)
        repository.updateSettings {
            it.copy(preventSleep = false, frontFlashlightColor = 0xFF000000.toInt())
        }

        repository.updateSettings { it.copy(flashlightShortcutNotificationEnabled = true) }
        val settings = repository.getSettings().first()

        assertFalse(settings.preventSleep)
        assertEquals(0xFF000000.toInt(), settings.frontFlashlightColor)
        assertTrue(settings.flashlightShortcutNotificationEnabled)
    }

    @Test
    fun `two concurrent edits both land`() = runTest {
        val repository = SettingsRepositoryImpl(application)

        kotlinx.coroutines.coroutineScope {
            launch { repository.updateSettings { it.copy(preventSleep = false) } }
            launch { repository.updateSettings { it.copy(flashlightShortcutNotificationEnabled = true) } }
        }
        val settings = repository.getSettings().first()

        assertFalse(settings.preventSleep)
        assertTrue(settings.flashlightShortcutNotificationEnabled)
    }

    @Test
    fun `stored colorTheme outside the nine normalizes to AUTO`() = runTest {
        application.getSharedPreferences("settings", Context.MODE_PRIVATE)
            .edit()
            .putString("color_theme", "NONEXISTENT_THEME")
            .apply()

        val settings = SettingsRepositoryImpl(application).getSettings().first()

        assertEquals("AUTO", settings.colorTheme)
        assertEquals("AUTO", ColorThemePrefs.getMode(application))
    }

    @Test
    fun `legacy appearance Dark preference survives update unchanged`() = runTest {
        application.getSharedPreferences("appearance", Context.MODE_PRIVATE)
            .edit()
            .putInt("theme", 2)
            .apply()

        val settings = SettingsRepositoryImpl(application).getSettings().first()

        assertEquals("DARK", settings.colorTheme)
        assertEquals("DARK", ColorThemePrefs.getMode(application))
    }

    @Test
    fun `unknown stored power_saving_trigger resolves to default`() = runTest {
        application.getSharedPreferences("settings", Context.MODE_PRIVATE)
            .edit()
            .putString("power_saving_trigger", "FUTURE_VALUE")
            .apply()

        val settings = SettingsRepositoryImpl(application).getSettings().first()

        assertEquals(PowerSavingTrigger.DEFAULT, settings.powerSavingTrigger)
    }
}

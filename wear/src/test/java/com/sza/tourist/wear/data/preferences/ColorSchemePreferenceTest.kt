package com.sza.tourist.wear.data.preferences

import com.sza.tourist.wear.domain.model.WearColorScheme
import com.sza.tourist.wear.domain.usecase.FakeWearPreferencesRepository
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotEquals
import org.junit.Test

/**
 * Unit tests for S2522 / TOURST-0139 watch colour scheme preference key and reactive updates.
 */
class ColorSchemePreferenceTest {

    @Test
    fun `color scheme preference addresses the FMS key name`() {
        assertEquals("wear_color_scheme", WearPreferenceKeys.COLOR_SCHEME.name)
    }

    @Test
    fun `color scheme key does not collide with other wear preference keys`() {
        val keyName = WearPreferenceKeys.COLOR_SCHEME.name
        assertNotEquals(keyName, WearPreferenceKeys.VIEW_MODE.name)
        assertNotEquals(keyName, WearPreferenceKeys.KEEP_SCREEN_AWAKE.name)
        assertNotEquals(keyName, WearPreferenceKeys.AUTO_ROTATION_ENABLED.name)
        assertNotEquals(keyName, WearPreferenceKeys.ONBOARDING_COMPLETED.name)
        assertNotEquals(keyName, WearPreferenceKeys.BACKGROUND_MODE.name)
        assertNotEquals(keyName, WearPreferenceKeys.WEAR_UNIT_SYSTEM.name)
    }

    @Test
    fun `color scheme updates reactively without restart`() = runTest {
        val repository = FakeWearPreferencesRepository()
        assertEquals(WearColorScheme.DARK, repository.colorScheme.first())

        repository.setColorScheme(WearColorScheme.LIGHT_GREEN)
        assertEquals(WearColorScheme.LIGHT_GREEN, repository.colorScheme.first())
        assertEquals(WearColorScheme.LIGHT_GREEN, repository.colorSchemeValue)

        repository.setColorScheme(WearColorScheme.DARK_RED)
        assertEquals(WearColorScheme.DARK_RED, repository.colorScheme.first())
    }
}

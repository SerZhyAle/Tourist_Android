package com.sza.tourist.wear.domain.usecase

import com.sza.tourist.wear.domain.model.WearBackground
import com.sza.tourist.wear.domain.model.WearBackgroundMode
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Test

/**
 * S2000: verifies the backdrop mode resolution and fallback behaviour of [ResolveWearBackgroundUseCase].
 *
 * Adapted for Tourist (TOURST-0128): Tourist has no phone-companion photo delivery or clock-style
 * sync, so `IMAGE` and `FOLLOW_PHONE` fall back to [WearBackground.BrandedAnimation].
 */
class ResolveWearBackgroundUseCaseTest {

    private val preferences = FakeWearPreferencesRepository()
    private val useCase = ResolveWearBackgroundUseCase(preferences)

    @Test
    fun `branded animation yields branded animation`() = runTest {
        preferences.setBackgroundMode(WearBackgroundMode.BRANDED_ANIMATION)
        assertEquals(WearBackground.BrandedAnimation, useCase().first())
    }

    @Test
    fun `branded still yields branded still`() = runTest {
        preferences.setBackgroundMode(WearBackgroundMode.BRANDED_STILL)
        assertEquals(WearBackground.BrandedStill, useCase().first())
    }

    @Test
    fun `image mode with no companion frame falls back to branded animation`() = runTest {
        preferences.setBackgroundMode(WearBackgroundMode.IMAGE)
        assertEquals(WearBackground.BrandedAnimation, useCase().first())
    }

    @Test
    fun `none mode yields WearBackground None`() = runTest {
        preferences.setBackgroundMode(WearBackgroundMode.NONE)
        assertEquals(WearBackground.None, useCase().first())
    }

    @Test
    fun `follow phone falls back to branded animation without phone companion sync`() = runTest {
        preferences.setBackgroundMode(WearBackgroundMode.FOLLOW_PHONE)
        assertEquals(WearBackground.BrandedAnimation, useCase().first())
    }
}

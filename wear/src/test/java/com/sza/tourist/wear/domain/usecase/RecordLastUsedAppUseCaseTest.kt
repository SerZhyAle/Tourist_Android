package com.sza.tourist.wear.domain.usecase

import com.sza.tourist.wear.domain.model.WearAppId
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

/**
 * S3116: verifies that [RecordLastUsedAppUseCase] records and updates the last opened kit program.
 */
class RecordLastUsedAppUseCaseTest {

    private val preferences = FakeWearPreferencesRepository()
    private val useCase = RecordLastUsedAppUseCase(preferences)

    @Test
    fun `before any program opens lastUsedApp is null`() = runTest {
        assertNull(preferences.lastUsedApp.first())
    }

    @Test
    fun `recording a program persists it and later launches replace it`() = runTest {
        useCase(WearAppId.STOPWATCH)
        assertEquals(WearAppId.STOPWATCH, preferences.lastUsedApp.first())

        useCase(WearAppId.TOURIST)
        assertEquals(WearAppId.TOURIST, preferences.lastUsedApp.first())
    }
}

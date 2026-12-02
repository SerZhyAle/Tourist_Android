package com.sza.tourist.wear.domain.usecase

import com.sza.tourist.wear.domain.model.PowerSavingTrigger
import com.sza.tourist.wear.domain.model.UnitSystem
import com.sza.tourist.wear.domain.model.WearSettingsPayload
import com.sza.tourist.wear.domain.repository.WearPreferencesRepository
import io.mockk.coVerify
import io.mockk.mockk
import kotlinx.coroutines.test.runTest
import org.junit.Test

/**
 * Trimmed from FastMediaSorter's test of the same name to the settings this product applies
 * (`unitSystem` and `powerSavingTrigger`).
 */
class ApplyWearSettingsUseCaseTest {

    private val repository: WearPreferencesRepository = mockk(relaxed = true)
    private val useCase = ApplyWearSettingsUseCase(repository)

    @Test
    fun `a payload carrying unitSystem and powerSavingTrigger applies both`() = runTest {
        useCase(WearSettingsPayload(unitSystem = "IMPERIAL", powerSavingTrigger = "BELOW_15"))

        coVerify(exactly = 1) { repository.setUnitSystem(UnitSystem.IMPERIAL) }
        coVerify(exactly = 1) { repository.setPowerSavingTrigger(PowerSavingTrigger.BELOW_15) }
    }

    @Test
    fun `null fields in payload leave the watch values untouched`() = runTest {
        // S1781: absence must not change the stored value - the S2462 gate reads it as "not sent".
        useCase(WearSettingsPayload(unitSystem = null, powerSavingTrigger = null))

        coVerify(exactly = 0) { repository.setUnitSystem(any()) }
        coVerify(exactly = 0) { repository.setPowerSavingTrigger(any()) }
    }

    @Test
    fun `fields the decoder did not report present are never applied`() = runTest {
        // Gson fabricates a value for an omitted key, so the value alone cannot say it arrived.
        useCase(
            WearSettingsPayload(unitSystem = "IMPERIAL", powerSavingTrigger = "BELOW_10"),
            presentFields = emptySet()
        )

        coVerify(exactly = 0) { repository.setUnitSystem(any()) }
        coVerify(exactly = 0) { repository.setPowerSavingTrigger(any()) }
    }

    @Test
    fun `an unknown unitSystem or powerSavingTrigger name resolves to the default instead of throwing`() = runTest {
        // Settings arrive over the wire from a phone that may be newer than this watch.
        useCase(WearSettingsPayload(unitSystem = "NAUTICAL", powerSavingTrigger = "BELOW_42"))

        coVerify(exactly = 1) { repository.setUnitSystem(UnitSystem.DEFAULT) }
        coVerify(exactly = 1) { repository.setPowerSavingTrigger(PowerSavingTrigger.DEFAULT) }
    }

    @Test
    fun `metric is applied like any other system`() = runTest {
        useCase(WearSettingsPayload(unitSystem = "METRIC"))

        coVerify(exactly = 1) { repository.setUnitSystem(UnitSystem.METRIC) }
        coVerify(exactly = 0) { repository.setPowerSavingTrigger(any()) }
    }
}

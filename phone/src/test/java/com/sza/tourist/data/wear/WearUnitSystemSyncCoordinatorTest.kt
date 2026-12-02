package com.sza.tourist.data.wear

import com.google.gson.Gson
import com.sza.tourist.domain.model.AppSettings
import com.sza.tourist.domain.model.PowerSavingTrigger
import com.sza.tourist.domain.model.UnitSystem
import com.sza.tourist.domain.model.WearEventEnvelope
import com.sza.tourist.domain.model.WearNode
import com.sza.tourist.domain.repository.SettingsRepository
import com.sza.tourist.domain.repository.WearableDataLayerRepository
import com.sza.tourist.domain.usecase.PushWearSettingsUseCase
import com.sza.tourist.service.WearDataLayerPaths
import io.mockk.coEvery
import io.mockk.coVerify
import io.mockk.every
import io.mockk.mockk
import kotlinx.coroutines.flow.flowOf
import kotlinx.coroutines.test.advanceUntilIdle
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Test

/**
 * S0008 / S2536: the unit-system and power-saving trigger push. New in this product - FastMediaSorter
 * pushes from a companion-screen button. Runs the ported [PushWearSettingsUseCase] over a mocked bridge
 * rather than mocking the use case, whose `Result` return does not mock cleanly.
 */
class WearUnitSystemSyncCoordinatorTest {

    private val settingsRepository = mockk<SettingsRepository>()
    private val bridge = mockk<WearableDataLayerRepository>()
    private val pushWearSettings = PushWearSettingsUseCase(bridge, Gson())
    private val sent = mutableListOf<Pair<String, String>>()

    private fun recordSends() {
        coEvery { bridge.putEnvelopeDataItem(any(), any()) } answers {
            val envelope = secondArg<WearEventEnvelope>()
            sent += firstArg<String>() to String(envelope.data, Charsets.UTF_8)
        }
    }

    @Test
    fun `the current settings are pushed at start and on every change of unit system or trigger`() = runTest {
        every { settingsRepository.getSettings() } returns flowOf(
            AppSettings(unitSystem = UnitSystem.METRIC, powerSavingTrigger = PowerSavingTrigger.BELOW_20),
            AppSettings(unitSystem = UnitSystem.IMPERIAL, powerSavingTrigger = PowerSavingTrigger.BELOW_20),
            AppSettings(unitSystem = UnitSystem.IMPERIAL, powerSavingTrigger = PowerSavingTrigger.BELOW_10),
        )
        coEvery { bridge.getConnectedNodes() } returns listOf(WearNode("node-1", "Watch"))
        recordSends()

        WearUnitSystemSyncCoordinator(settingsRepository, pushWearSettings, this).start()
        advanceUntilIdle()

        assertEquals(
            listOf(
                WearDataLayerPaths.SETTINGS_PUSH to """{"unitSystem":"METRIC","powerSavingTrigger":"BELOW_20"}""",
                WearDataLayerPaths.SETTINGS_PUSH to """{"unitSystem":"IMPERIAL","powerSavingTrigger":"BELOW_20"}""",
                WearDataLayerPaths.SETTINGS_PUSH to """{"unitSystem":"IMPERIAL","powerSavingTrigger":"BELOW_10"}""",
            ),
            sent,
        )
    }

    @Test
    fun `a second start does not add a second collector`() = runTest {
        every { settingsRepository.getSettings() } returns flowOf(
            AppSettings(unitSystem = UnitSystem.IMPERIAL, powerSavingTrigger = PowerSavingTrigger.OFF),
        )
        coEvery { bridge.getConnectedNodes() } returns listOf(WearNode("node-1", "Watch"))
        recordSends()
        val coordinator = WearUnitSystemSyncCoordinator(settingsRepository, pushWearSettings, this)

        coordinator.start()
        coordinator.start()
        advanceUntilIdle()

        assertEquals(1, sent.size)
    }

    @Test
    fun `a push with no watch connected is not an error and the next change still pushes`() = runTest {
        every { settingsRepository.getSettings() } returns flowOf(
            AppSettings(unitSystem = UnitSystem.METRIC, powerSavingTrigger = PowerSavingTrigger.BELOW_20),
            AppSettings(unitSystem = UnitSystem.IMPERIAL, powerSavingTrigger = PowerSavingTrigger.BELOW_15),
        )
        coEvery { bridge.getConnectedNodes() } returnsMany
            listOf(emptyList(), listOf(WearNode("node-1", "Watch")))
        recordSends()

        WearUnitSystemSyncCoordinator(settingsRepository, pushWearSettings, this).start()
        advanceUntilIdle()

        assertEquals(
            listOf(WearDataLayerPaths.SETTINGS_PUSH to """{"unitSystem":"IMPERIAL","powerSavingTrigger":"BELOW_15"}"""),
            sent,
        )
        coVerify(exactly = 2) { bridge.getConnectedNodes() }
    }
}

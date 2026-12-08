package com.sza.tourist.ui.sos

import com.sza.tourist.domain.model.AppSettings
import com.sza.tourist.domain.model.sos.SosMode
import com.sza.tourist.domain.repository.SettingsRepository
import com.sza.tourist.domain.usecase.sos.GetSosModeUseCase
import com.sza.tourist.domain.usecase.sos.SaveSosModeUseCase
import com.sza.tourist.domain.usecase.wear.SendSosCommandToWatchUseCase
import com.sza.tourist.testing.MainDispatcherRule
import io.mockk.coEvery
import io.mockk.coVerify
import io.mockk.every
import io.mockk.mockk
import io.mockk.slot
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.test.advanceUntilIdle
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test

/** S5141 as carried by TOURST-0148: the screen opens idle and only an explicit Start, or a watch start, signals. */
@OptIn(ExperimentalCoroutinesApi::class)
class SosViewModelTest {

    @get:Rule
    val dispatcherRule = MainDispatcherRule()

    private fun repository(flow: MutableStateFlow<AppSettings>): SettingsRepository {
        val editSlot = slot<(AppSettings) -> AppSettings>()
        return mockk {
            every { getSettings() } returns flow
            coEvery { updateSettings(capture(editSlot)) } coAnswers {
                flow.value = editSlot.captured.invoke(flow.value)
            }
        }
    }

    private fun newViewModel(
        flow: MutableStateFlow<AppSettings>,
        sendSos: SendSosCommandToWatchUseCase,
        scope: CoroutineScope,
        soundAvailable: Boolean = true,
    ): SosViewModel {
        val repo = repository(flow)
        val torchManager: SosTorchManager = mockk(relaxed = true) {
            every { isLit } returns MutableStateFlow(false)
            every { torchAvailable } returns MutableStateFlow(true)
        }
        val soundGenerator: SosSoundGenerator = mockk(relaxed = true) {
            every { available } returns MutableStateFlow(soundAvailable)
        }
        return SosViewModel(
            getSosMode = GetSosModeUseCase(repo),
            saveSosMode = SaveSosModeUseCase(repo),
            sendSosCommandToWatch = sendSos,
            applicationScope = scope,
            torchManager = torchManager,
            soundGenerator = soundGenerator,
        )
    }

    @Test
    fun `resolveInitialMode without watch mode preselects the stored mode and starts nothing`() =
        runTest(dispatcherRule.testDispatcher) {
            val flow = MutableStateFlow(AppSettings(sosMode = SosMode.SOUND_ONLY))
            val sendSos: SendSosCommandToWatchUseCase = mockk(relaxed = true)
            val viewModel = newViewModel(flow, sendSos, this)

            val startNow = viewModel.resolveInitialMode(requested = null)
            advanceUntilIdle()

            assertFalse(startNow)
            assertEquals(SosMode.SOUND_ONLY, viewModel.mode.value)
            coVerify(exactly = 0) { sendSos.start(any()) }
        }

    @Test
    fun `resolveInitialMode with watch mode adopts, persists and starts it without echoing start back to watch`() =
        runTest(dispatcherRule.testDispatcher) {
            val flow = MutableStateFlow(AppSettings(sosMode = SosMode.ALL))
            val sendSos: SendSosCommandToWatchUseCase = mockk(relaxed = true)
            val viewModel = newViewModel(flow, sendSos, this)

            val startNow = viewModel.resolveInitialMode(requested = SosMode.LIGHT_ONLY)
            advanceUntilIdle()

            assertTrue(startNow)
            assertEquals(SosMode.LIGHT_ONLY, viewModel.mode.value)
            assertEquals(SosMode.LIGHT_ONLY, flow.value.sosMode)
            coVerify(exactly = 0) { sendSos.start(any()) }
        }

    @Test
    fun `select while idle updates and persists the mode and tells no watch`() =
        runTest(dispatcherRule.testDispatcher) {
            val flow = MutableStateFlow(AppSettings(sosMode = SosMode.ALL))
            val sendSos: SendSosCommandToWatchUseCase = mockk(relaxed = true)
            val viewModel = newViewModel(flow, sendSos, this)

            val reshape = viewModel.select(SosMode.SOUND_ONLY)
            advanceUntilIdle()

            assertFalse(reshape)
            assertEquals(SosMode.SOUND_ONLY, viewModel.mode.value)
            assertEquals(SosMode.SOUND_ONLY, flow.value.sosMode)
            coVerify(exactly = 0) { sendSos.start(any()) }
        }

    @Test
    fun `confirmStart answers the chosen mode and asks the watch for the same`() =
        runTest(dispatcherRule.testDispatcher) {
            val flow = MutableStateFlow(AppSettings(sosMode = SosMode.ALL))
            val sendSos: SendSosCommandToWatchUseCase = mockk(relaxed = true)
            val viewModel = newViewModel(flow, sendSos, this)

            viewModel.resolveInitialMode(requested = null)
            advanceUntilIdle()
            val started = viewModel.confirmStart()
            advanceUntilIdle()

            assertEquals(SosMode.ALL, started)
            coVerify(exactly = 1) { sendSos.start(SosMode.ALL) }
        }

    @Test
    fun `confirmStart refuses sound only while the siren cannot open`() =
        runTest(dispatcherRule.testDispatcher) {
            val flow = MutableStateFlow(AppSettings(sosMode = SosMode.SOUND_ONLY))
            val sendSos: SendSosCommandToWatchUseCase = mockk(relaxed = true)
            val viewModel = newViewModel(flow, sendSos, this, soundAvailable = false)

            viewModel.resolveInitialMode(requested = null)
            advanceUntilIdle()

            assertFalse(viewModel.canStart(SosMode.SOUND_ONLY))
            assertTrue(viewModel.canStart(SosMode.LIGHT_ONLY))
            assertNull(viewModel.confirmStart())
            advanceUntilIdle()
            coVerify(exactly = 0) { sendSos.start(any()) }
        }

    @Test
    fun `requestStopEverywhere dispatches stop on applicationScope`() =
        runTest(dispatcherRule.testDispatcher) {
            val flow = MutableStateFlow(AppSettings())
            val sendSos: SendSosCommandToWatchUseCase = mockk(relaxed = true)
            val viewModel = newViewModel(flow, sendSos, this)

            viewModel.requestStopEverywhere()
            advanceUntilIdle()

            coVerify(exactly = 1) { sendSos.stop() }
        }
}

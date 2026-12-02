package com.sza.tourist.wear.domain.usecase

import android.content.Context
import com.sza.tourist.wear.R
import com.sza.tourist.wear.domain.capability.WearRestrictedCapabilities
import com.sza.tourist.wear.domain.catalog.WearAppCatalog
import com.sza.tourist.wear.domain.model.WearDestinationId
import com.sza.tourist.wear.domain.model.WearLaunchTarget
import com.sza.tourist.wear.domain.model.WearTileContent
import com.sza.tourist.wear.domain.model.WearTileKind
import com.sza.tourist.wear.domain.model.destinationFor
import com.sza.tourist.wear.domain.repository.WearStopwatchSessionRepository
import com.sza.tourist.wear.domain.stopwatch.WearStopwatchEngine
import com.sza.tourist.wear.domain.stopwatch.WearStopwatchState
import io.mockk.coEvery
import io.mockk.every
import io.mockk.mockk
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Before
import org.junit.Test

class LoadWearTileContentUseCaseTest {

    private lateinit var useCase: LoadWearTileContentUseCase
    private var stopwatch = WearStopwatchState.initial(WearStopwatchState.DEFAULT_COUNT)

    private fun sessionAnsweringStopwatch(): WearStopwatchSessionRepository {
        val session = mockk<WearStopwatchSessionRepository>()
        coEvery { session.current() } answers { stopwatch }
        return session
    }

    private fun contextAnsweringResourceIds(): Context {
        val context = mockk<Context>()
        every { context.getString(any()) } answers { firstArg<Int>().toString() }
        return context
    }

    @Before
    fun setUp() {
        stopwatch = WearStopwatchState.initial(WearStopwatchState.DEFAULT_COUNT)
        useCase = LoadWearTileContentUseCase(
            contextAnsweringResourceIds(),
            TileContentFakeCapabilities(),
            sessionAnsweringStopwatch()
        )
    }

    @Test
    fun `the programs grid carries one shortcut per catalog record in catalog order`() = runTest {
        val content = useCase(WearTileKind.PROGRAMS) as WearTileContent.Shortcuts

        assertEquals(
            WearAppCatalog.apps(TileContentFakeCapabilities())
                .map { WearLaunchTarget.Destination(destinationFor(it.id)) },
            content.entries.map { it.launchTarget }
        )
    }

    @Test
    fun `the programs grid leads back to the stopwatch while a participant runs`() = runTest {
        stopwatch = WearStopwatchEngine.startOrLap(stopwatch, 0, STARTED_AT)

        val running = (useCase(WearTileKind.PROGRAMS) as WearTileContent.Shortcuts).running

        assertEquals(WearDestinationId.STOPWATCH, running?.destinationId)
        assertEquals(R.string.wear_tile_programs_stopwatch_running.toString(), running?.label)
        assertEquals(
            R.string.wear_tile_programs_stopwatch_running_desc.toString(),
            running?.contentDescription
        )
    }

    @Test
    fun `the programs grid leads nowhere while the stopwatch is idle`() = runTest {
        val content = useCase(WearTileKind.PROGRAMS) as WearTileContent.Shortcuts

        assertNull(content.running)
    }

    @Test
    fun `the programs grid leads nowhere once the stopwatch is stopped`() = runTest {
        val started = WearStopwatchEngine.startOrLap(stopwatch, 0, STARTED_AT)
        stopwatch = WearStopwatchEngine.stopOrReset(started, 0, STARTED_AT + RAN_FOR)

        val content = useCase(WearTileKind.PROGRAMS) as WearTileContent.Shortcuts

        assertNull(content.running)
    }

    private companion object {
        const val STARTED_AT = 10_000L
        const val RAN_FOR = 5_000L
    }
}

private class TileContentFakeCapabilities : WearRestrictedCapabilities {
    override val locksSystemShade: Boolean = false
    override val offersHealthFeatures: Boolean = true
    override val offersBodySensorReadings: Boolean = true
    override val offersScreenTakeoverPrograms: Boolean = true
}

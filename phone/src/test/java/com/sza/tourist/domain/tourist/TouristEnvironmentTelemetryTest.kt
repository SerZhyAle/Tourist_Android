package com.sza.tourist.domain.tourist

import com.sza.tourist.data.sensors.EnvironmentSensorReadingSource
import com.sza.tourist.domain.model.sensors.PressureReading
import com.sza.tourist.domain.model.tourist.TouristDashboardState
import com.sza.tourist.domain.model.tourist.TouristTripSnapshot
import com.sza.tourist.domain.repository.TouristTripRepository
import io.mockk.coEvery
import io.mockk.every
import io.mockk.mockk
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.flow.MutableSharedFlow
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.emptyFlow
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Test

/**
 * The trip's climb against the barometer's anchors: on a cold start the altitude is first approximate and is
 * corrected when the weather brings the sea-level pressure, and a phone on a table has climbed nothing.
 */
@OptIn(ExperimentalCoroutinesApi::class)
class TouristEnvironmentTelemetryTest {

    private val pressure = MutableSharedFlow<PressureReading>()
    private val tripTracker = TouristTripTracker(
        mockk<TouristTripRepository>(relaxed = true).also { coEvery { it.load() } returns TouristTripSnapshot.EMPTY },
    )
    private val telemetry = TouristEnvironmentTelemetry(
        mockk<EnvironmentSensorReadingSource>().also {
            every { it.pressure() } returns pressure
            every { it.light() } returns emptyFlow()
            every { it.magneticField() } returns emptyFlow()
            every { it.level() } returns emptyFlow()
        },
        mockk(),
        tripTracker,
    )

    @Test
    fun `a new anchor corrects the altitude and is no climb`() = runTest {
        val state = MutableStateFlow(TouristDashboardState())
        val seaLevel = MutableStateFlow<Double?>(null)
        val fix = MutableStateFlow<TouristEnvironmentTelemetry.GpsAltitudeFix?>(null)
        telemetry.launchIn(backgroundScope, state, seaLevel, fix)
        runCurrent()

        pressure.emit(PressureReading(1000f, T0))
        runCurrent()
        val approximate = state.value.pressure.baroAltitudeMeters ?: 0.0
        fix.value = TouristEnvironmentTelemetry.GpsAltitudeFix(140.0, 4f)
        pressure.emit(PressureReading(1000f, T0 + SECOND_MS))
        seaLevel.value = 1020.0
        pressure.emit(PressureReading(1000f, T0 + 2 * SECOND_MS))
        runCurrent()

        assertEquals(110.9, approximate, 1.0)
        assertEquals(166.7, state.value.pressure.baroAltitudeMeters ?: 0.0, 1.0)
        assertEquals(0.0, tripTracker.snapshot.value.gainMeters, 0.0)
        assertEquals(0.0, tripTracker.snapshot.value.lossMeters, 0.0)
    }

    @Test
    fun `a real climb of ten metres is counted with or without an anchor`() = runTest {
        val seaLevel = MutableStateFlow<Double?>(null)
        telemetry.launchIn(
            backgroundScope,
            MutableStateFlow(TouristDashboardState()),
            seaLevel,
            MutableStateFlow(null),
        )
        runCurrent()

        pressure.emit(PressureReading(1000f, T0))
        pressure.emit(PressureReading(998.8f, T0 + SECOND_MS))
        seaLevel.value = 1020.0
        pressure.emit(PressureReading(997.6f, T0 + 2 * SECOND_MS))
        runCurrent()

        assertEquals(20.2, tripTracker.snapshot.value.gainMeters, 0.5)
    }

    private companion object {
        const val T0 = 1_000_000L
        const val SECOND_MS = 1_000L
    }
}

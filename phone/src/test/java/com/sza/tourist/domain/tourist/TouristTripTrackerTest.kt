package com.sza.tourist.domain.tourist

import com.sza.tourist.domain.model.tourist.ElevationSource
import com.sza.tourist.domain.model.tourist.PressureSample
import com.sza.tourist.domain.model.tourist.TouristTripSnapshot
import com.sza.tourist.domain.repository.TouristTripRepository
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class TouristTripTrackerTest {

    private class FakeRepository(var stored: TouristTripSnapshot) : TouristTripRepository {
        var loads = 0

        override suspend fun load(): TouristTripSnapshot {
            loads++
            return stored
        }

        override suspend fun save(snapshot: TouristTripSnapshot) {
            stored = snapshot
        }
    }

    @Test
    fun `a loaded trip is not overwritten by a second load`() = runTest {
        val repository = FakeRepository(TouristTripSnapshot(startedAtMillis = 1L, distanceMeters = 100.0))
        val tracker = TouristTripTracker(repository)

        tracker.ensureLoaded()
        repository.stored = TouristTripSnapshot.EMPTY
        tracker.ensureLoaded()

        assertEquals(1, repository.loads)
        assertEquals(100.0, tracker.snapshot.value.distanceMeters, 0.001)
    }

    @Test
    fun `reset persists an empty trip with the pressure samples kept`() = runTest {
        val samples = listOf(PressureSample(5L, 1000f))
        val repository = FakeRepository(
            TouristTripSnapshot(startedAtMillis = 1L, distanceMeters = 100.0, pressureSamples = samples),
        )
        val tracker = TouristTripTracker(repository)
        tracker.ensureLoaded()

        tracker.reset()

        assertNull(repository.stored.startedAtMillis)
        assertEquals(0.0, repository.stored.distanceMeters, 0.001)
        assertEquals(samples, repository.stored.pressureSamples)
    }

    @Test
    fun `a resting device adds no climb while the weather moves the pressure`() = runTest {
        val tracker = TouristTripTracker(FakeRepository(TouristTripSnapshot.EMPTY))
        tracker.ensureLoaded()

        // Three hours on a table, 0.5 hPa an hour, the dashboard open: about 13 m of false height.
        for (second in 0..THREE_HOURS_S) {
            tracker.read(1005f - second * HPA_PER_SECOND, second * SECOND_MS)
        }
        // Then the dashboard is closed for an hour and opened again.
        tracker.read(1003f, (THREE_HOURS_S + HOUR_S) * SECOND_MS)

        assertEquals(0.0, tracker.snapshot.value.gainMeters, 0.001)
        assertEquals(0.0, tracker.snapshot.value.lossMeters, 0.001)
    }

    @Test
    fun `a walk uphill counts its whole climb`() = runTest {
        val tracker = TouristTripTracker(FakeRepository(TouristTripSnapshot.EMPTY))
        tracker.ensureLoaded()

        // An hour at 5 km/h with 36 hPa of climb, about 310 m.
        for (second in 0..HOUR_S) {
            tracker.onMotion(WALK_KMH, 1.4, 5f, second * SECOND_MS)
            tracker.read(1000f - second * 0.01f, second * SECOND_MS)
        }

        val climb = tracker.snapshot.value.lastElevationMeters!! - standard(1000f)
        assertEquals(climb, tracker.snapshot.value.gainMeters, 0.1)
        assertEquals(310.0, climb, 10.0)
    }

    @Test
    fun `a climb with the dashboard closed is counted`() = runTest {
        val tracker = TouristTripTracker(FakeRepository(TouristTripSnapshot.EMPTY))
        tracker.ensureLoaded()

        tracker.read(1000f, 0L)
        tracker.read(976f, 45 * 60 * SECOND_MS)

        assertEquals(198.0, tracker.snapshot.value.gainMeters, 5.0)
    }

    private fun standard(hectopascals: Float): Double =
        BarometricAltitudeCalibrator().altitude(hectopascals, null, null, null).standardMetres

    private fun TouristTripTracker.read(hectopascals: Float, atMillis: Long) {
        onPressure(PressureSample(atMillis, hectopascals))
        onElevation(standard(hectopascals), ElevationSource.BAROMETER)
    }

    private companion object {
        const val SECOND_MS = 1_000L
        const val HOUR_S = 3_600
        const val THREE_HOURS_S = 10_800
        const val HPA_PER_SECOND = 0.5f / HOUR_S
        const val WALK_KMH = 5f
    }
}

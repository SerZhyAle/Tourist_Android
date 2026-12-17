package com.sza.tourist.domain.tourist

import com.sza.tourist.domain.model.tourist.ElevationSource
import com.sza.tourist.domain.model.tourist.PressureSample
import com.sza.tourist.domain.model.tourist.PressureTrendResult
import com.sza.tourist.domain.model.tourist.TouristTripSnapshot
import com.sza.tourist.domain.repository.TouristTripRepository
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.flow.updateAndGet
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import java.util.concurrent.TimeUnit
import javax.inject.Inject
import javax.inject.Singleton

/**
 * Owns the one Tourist trip of the process - its accumulation, its persistence and its reset.
 *
 * A singleton because the trip outlives one dashboard subscription: leaving the screen and coming back
 * continues the same trip, and the persisted copy carries it across a process restart.
 */
@Singleton
class TouristTripTracker @Inject constructor(
    private val repository: TouristTripRepository,
) {

    private val accumulator = TripAccumulator()
    private val trendCalculator = PressureTrendCalculator()
    private val calibrator = BarometricAltitudeCalibrator()
    private val loadMutex = Mutex()
    private val state = MutableStateFlow(TouristTripSnapshot.EMPTY)
    private val slopeWindow = MutableStateFlow<List<Pair<Double, Double>>>(emptyList())

    @Volatile
    private var loaded = false

    @Volatile
    private var lastPersistedAtMillis = 0L

    /** Time and distance of the last pressure reading; null until this process has had one. */
    @Volatile
    private var lastPressure: PressureMark? = null

    @Volatile
    private var lastStepsSinceBoot: Long? = null

    val snapshot: StateFlow<TouristTripSnapshot> = state.asStateFlow()

    suspend fun ensureLoaded() {
        loadMutex.withLock {
            if (!loaded) {
                state.value = repository.load()
                loaded = true
            }
        }
    }

    fun onMotion(speedKmh: Float?, distanceDeltaMeters: Double, horizontalAccuracyM: Float?, atMillis: Long) {
        state.update { accumulator.onMotion(it, speedKmh, distanceDeltaMeters, horizontalAccuracyM, atMillis) }
    }

    fun onElevation(metres: Double, source: ElevationSource) {
        val updated = state.updateAndGet { accumulator.onElevation(it, metres, source) }
        if (updated.elevationSource == source) {
            slopeWindow.update { (it + (updated.distanceMeters to metres)).takeLast(SLOPE_WINDOW_SIZE) }
        }
    }

    /**
     * FMSAND-5666: adds the steps taken since the previous reading. Counting begins only on an empty trip,
     * so a trip already running without a count keeps none instead of showing a partial figure. The last
     * reading stays in memory: steps-since-boot restarts at a reboot, and a stale anchor would add a jump.
     */
    fun onSteps(stepsSinceBoot: Long) {
        val previous = lastStepsSinceBoot
        lastStepsSinceBoot = stepsSinceBoot
        val delta = previous?.let { (stepsSinceBoot - it).coerceAtLeast(0L) } ?: 0L
        state.update { trip ->
            when {
                trip.steps != null -> trip.copy(steps = trip.steps + delta)
                trip.startedAtMillis == null -> trip.copy(steps = 0L)
                else -> trip
            }
        }
    }

    /** FMSAND-5666: the trip as it stands, read from disk first if this process has not yet. */
    suspend fun current(): TouristTripSnapshot {
        ensureLoaded()
        return state.value
    }

    fun onPressure(sample: PressureSample) {
        val metres = calibrator.altitude(sample.hectopascals, null, null, null).standardMetres
        val previous = lastPressure
        val updated = state.updateAndGet {
            // Ground covered since the last reading is a walk, and its whole climb counts.
            val standing = previous == null || it.distanceMeters <= previous.distanceMeters
            val since = previous?.atMillis ?: it.pressureSamples.lastOrNull()?.atMillis
            val settled = if (standing && since != null) {
                accumulator.followWeather(it, metres, sample.atMillis - since)
            } else {
                it
            }
            settled.copy(pressureSamples = trendCalculator.append(it.pressureSamples, sample))
        }
        lastPressure = PressureMark(sample.atMillis, updated.distanceMeters)
    }

    fun pressureTrend(nowMillis: Long): PressureTrendResult =
        trendCalculator.trend(state.value.pressureSamples, nowMillis)

    fun slopePercent(): Float? = accumulator.slopePercent(slopeWindow.value)

    fun baroAltitude(
        pressureHpa: Float,
        seaLevelHpa: Double?,
        gpsAltitudeM: Double?,
        gpsVerticalAccuracyM: Float?,
    ): BarometricAltitudeCalibrator.BaroAltitude =
        calibrator.altitude(pressureHpa, seaLevelHpa, gpsAltitudeM, gpsVerticalAccuracyM)

    /** Called on every accepted sample; writes at most once per [PERSIST_INTERVAL_MS]. */
    suspend fun persistIfDue(nowMillis: Long) {
        if (nowMillis - lastPersistedAtMillis >= PERSIST_INTERVAL_MS) {
            persist(nowMillis)
        }
    }

    suspend fun persist(nowMillis: Long = System.currentTimeMillis()) {
        lastPersistedAtMillis = nowMillis
        repository.save(state.value)
    }

    suspend fun reset() {
        state.update { accumulator.reset(it) }
        slopeWindow.value = emptyList()
        persist()
    }

    private class PressureMark(val atMillis: Long, val distanceMeters: Double)

    private companion object {
        const val SLOPE_WINDOW_SIZE = 30
        val PERSIST_INTERVAL_MS = TimeUnit.SECONDS.toMillis(15)
    }
}

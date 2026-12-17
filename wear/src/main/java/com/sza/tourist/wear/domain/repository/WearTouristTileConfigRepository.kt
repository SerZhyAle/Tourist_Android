package com.sza.tourist.wear.domain.repository

import com.sza.tourist.wear.domain.model.WearTouristTilesPayload
import com.sza.tourist.wear.domain.tourist.WearTouristTileConfig
import com.sza.tourist.wear.domain.tourist.WearTouristTilePreset
import com.sza.tourist.wear.domain.usecase.ObserveWearTouristCounterUseCase
import com.sza.tourist.wear.domain.usecase.ObserveWearTouristDashboardUseCase
import com.sza.tourist.wear.domain.usecase.ObserveWearTouristWaypointUseCase
import com.sza.tourist.wear.domain.usecase.ObserveWearTouristWeatherUseCase
import kotlinx.coroutines.flow.StateFlow
import javax.inject.Inject

/**
 * FMSAND-5668: persistent storage for Wear OS Tourist tile visibility, order, and preset state.
 */
interface WearTouristTileConfigRepository {

    val config: StateFlow<WearTouristTileConfig>

    suspend fun ensureLoaded()

    suspend fun applyPhoneSync(payload: WearTouristTilesPayload)

    suspend fun setPreset(preset: WearTouristTilePreset)
}

/**
 * FMSAND-5668: bundles the Wear Tourist observation streams consumed by `TouristViewModel` to
 * keep its constructor parameter count bounded.
 */
class WearTouristDashboardFeeds @Inject constructor(
    val observeTelemetry: ObserveWearTouristDashboardUseCase,
    val observeWeather: ObserveWearTouristWeatherUseCase,
    val observeCounter: ObserveWearTouristCounterUseCase,
    val observeWaypoint: ObserveWearTouristWaypointUseCase,
    val tileConfigRepository: WearTouristTileConfigRepository,
)

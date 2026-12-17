package com.sza.tourist.ui.tourist

import com.sza.tourist.domain.usecase.sensors.ObserveDeviceAttitudeUseCase
import com.sza.tourist.domain.usecase.tourist.ObserveTouristCounterUseCase
import com.sza.tourist.domain.usecase.tourist.ObserveTouristDashboardUseCase
import com.sza.tourist.domain.usecase.tourist.ObserveTouristTileConfigUseCase
import com.sza.tourist.domain.usecase.tourist.ObserveWatchTouristHealthUseCase
import javax.inject.Inject

/**
 * FMSAND-5668: bundles the live telemetry and tile-config observation streams consumed by
 * [TouristInfoViewModel] to keep its constructor parameter count bounded.
 */
class TouristDashboardFeeds @Inject constructor(
    val dashboard: ObserveTouristDashboardUseCase,
    val watchHealth: ObserveWatchTouristHealthUseCase,
    val counter: ObserveTouristCounterUseCase,
    val attitude: ObserveDeviceAttitudeUseCase,
    val tileConfig: ObserveTouristTileConfigUseCase,
)

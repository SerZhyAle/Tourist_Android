package com.sza.tourist.domain.repository

import com.sza.tourist.domain.model.tourist.TouristTileConfig
import kotlinx.coroutines.flow.StateFlow

/**
 * FMSAND-5668: persistent storage for phone Tourist dashboard tile visibility, order, and watch sync.
 */
interface TouristTileConfigRepository {

    val config: StateFlow<TouristTileConfig>

    suspend fun ensureLoaded()

    suspend fun update(transform: (TouristTileConfig) -> TouristTileConfig): TouristTileConfig
}

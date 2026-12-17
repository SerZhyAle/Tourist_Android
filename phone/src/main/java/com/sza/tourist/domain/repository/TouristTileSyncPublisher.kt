package com.sza.tourist.domain.repository

import com.sza.tourist.domain.model.tourist.TouristTileConfig

/**
 * FMSAND-5668: flavor-isolated publisher pushing phone Tourist tile layout config to the paired watch.
 */
interface TouristTileSyncPublisher {

    val isSupported: Boolean

    suspend fun publish(config: TouristTileConfig)
}

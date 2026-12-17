package com.sza.tourist.data.wear

import com.google.gson.Gson
import com.sza.tourist.core.util.rethrowIfCancellation
import com.sza.tourist.domain.model.WearEventEnvelope
import com.sza.tourist.domain.model.WearTouristTilesPayload
import com.sza.tourist.domain.model.toWire
import com.sza.tourist.domain.model.tourist.TouristTileConfig
import com.sza.tourist.domain.repository.TouristTileSyncPublisher
import com.sza.tourist.domain.repository.WearableDataLayerRepository
import com.sza.tourist.service.WearDataLayerPaths
import timber.log.Timber
import javax.inject.Inject

/**
 * FMSAND-5668: publishes the phone's Tourist tile config as one Data Item for the paired watch.
 *
 * Tourist always ships its watch app across both variants, so watch sync is always supported
 * without a flavor capability guard (TOURST-0209, matching WearTouristSpotSyncPublisher).
 */
class WearTouristTileSyncPublisher @Inject constructor(
    private val gson: Gson,
    private val wearableRepository: WearableDataLayerRepository,
) : TouristTileSyncPublisher {

    override val isSupported: Boolean = true

    override suspend fun publish(config: TouristTileConfig) {
        if (!isSupported || !config.syncToWatch) return
        runCatching {
            val now = System.currentTimeMillis()
            val payload: WearTouristTilesPayload = config.toWire(now)
            val envelope = WearEventEnvelope(
                eventType = WearDataLayerPaths.EVENT_TOURIST_TILES,
                sentAt = now,
                data = gson.toJson(payload).toByteArray(Charsets.UTF_8),
            )
            wearableRepository.putEnvelopeDataItem(WearDataLayerPaths.TOURIST_TILES_FROM_PHONE, envelope)
        }.onFailure { e ->
            e.rethrowIfCancellation()
            Timber.w(e, "Tourist tile config not sent to the watch")
        }
    }
}

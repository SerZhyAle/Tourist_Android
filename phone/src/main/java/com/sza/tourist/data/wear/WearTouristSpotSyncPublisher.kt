package com.sza.tourist.data.wear

import com.google.gson.Gson
import com.sza.tourist.core.util.rethrowIfCancellation
import com.sza.tourist.domain.model.WearEventEnvelope
import com.sza.tourist.domain.model.WearTouristSpotsPayload
import com.sza.tourist.domain.model.toWire
import com.sza.tourist.domain.model.tourist.SavedSpotsSnapshot
import com.sza.tourist.domain.repository.TouristSpotSyncPublisher
import com.sza.tourist.domain.repository.WearableDataLayerRepository
import com.sza.tourist.service.WearDataLayerPaths
import timber.log.Timber
import javax.inject.Inject

/**
 * FMSAND-5665: publishes the phone's saved spots as one Data Item for the watch.
 *
 * A Data Item rather than a message: it waits out a disconnection and the watch merges it on arrival.
 * Tourist always ships its watch app, so the publisher is not gated on a watch capability (TOURST-0202).
 */
class WearTouristSpotSyncPublisher @Inject constructor(
    private val gson: Gson,
    private val wearableRepository: WearableDataLayerRepository,
) : TouristSpotSyncPublisher {

    override suspend fun publish(snapshot: SavedSpotsSnapshot) {
        runCatching {
            val now = System.currentTimeMillis()
            val payload = WearTouristSpotsPayload(spots = snapshot.spots.map { it.toWire() }, sentAtMs = now)
            val envelope = WearEventEnvelope(
                eventType = WearDataLayerPaths.EVENT_TOURIST_SPOTS,
                sentAt = now,
                data = gson.toJson(payload).toByteArray(Charsets.UTF_8),
            )
            wearableRepository.putEnvelopeDataItem(WearDataLayerPaths.TOURIST_SPOTS_FROM_PHONE, envelope)
        }.onFailure { e ->
            e.rethrowIfCancellation()
            Timber.w(e, "Tourist saved spots not sent to the watch")
        }
    }
}

package com.sza.tourist.domain.usecase

import com.google.gson.Gson
import com.sza.tourist.core.util.rethrowIfCancellation
import com.sza.tourist.domain.model.WearEventEnvelope
import com.sza.tourist.domain.model.WearFaceSlotsPayload
import com.sza.tourist.domain.repository.WearFaceSlotsRepository
import com.sza.tourist.domain.repository.WearableDataLayerRepository
import com.sza.tourist.service.WearDataLayerPaths
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.FlowPreview
import kotlinx.coroutines.Job
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.catch
import kotlinx.coroutines.flow.collectLatest
import kotlinx.coroutines.flow.debounce
import kotlinx.coroutines.flow.distinctUntilChanged
import kotlinx.coroutines.flow.map
import kotlinx.coroutines.launch
import timber.log.Timber
import javax.inject.Inject

/**
 * S3558: publishes what each watch face button is set to, on every change.
 *
 * It does not wait for a connected watch: the assignment is state carried by a Data Item, which the Data Layer
 * delivers on reconnect, so a choice made while the watch is away must still be put rather than dropped.
 *
 * Trimmed to the kit (TOURST-0133): FastMediaSorter gates the publisher on its Wear-companion switch; this
 * product has no such switch, so it publishes whenever the Data Layer accepts the item.
 */
class PushWearFaceSlotsUseCase @Inject constructor(
    private val wearableRepository: WearableDataLayerRepository,
    private val gson: Gson,
    private val faceSlotsRepository: WearFaceSlotsRepository,
) {

    fun observeAndPush(scope: CoroutineScope): Job = scope.launch {
        observeSlots()
            // The collector lives for the whole process; a throw escaping it would reach the default
            // uncaught-exception handler, a process-wide surface this feature must not take down.
            .catch { Timber.w(it, "Wear face slots: assignment stream failed") }
            .collectLatest { slots ->
                push(slots).onFailure { Timber.w(it, "Wear face slots not pushed") }
            }
    }

    // Debounced so a quick run of picks across the six rows costs one Data Layer sync, not six.
    @OptIn(FlowPreview::class)
    private fun observeSlots(): Flow<WearFaceSlotsPayload> = faceSlotsRepository.observe()
        .map { WearFaceSlotsPayload.from(it) }
        .debounce(DEBOUNCE_MS)
        .distinctUntilChanged()

    private suspend fun push(slots: WearFaceSlotsPayload): Result<Unit> = runCatching {
        val sentAt = System.currentTimeMillis()
        val payloadBytes = gson.toJson(slots.copy(sentAt = sentAt)).toByteArray(Charsets.UTF_8)
        val envelope = WearEventEnvelope(
            eventType = WearDataLayerPaths.EVENT_FACE_SLOTS,
            sentAt = sentAt,
            data = payloadBytes,
        )
        wearableRepository.putEnvelopeDataItem(WearDataLayerPaths.FACE_SLOTS, envelope)
    }.onFailure { it.rethrowIfCancellation() }

    private companion object {
        const val DEBOUNCE_MS = 300L
    }
}

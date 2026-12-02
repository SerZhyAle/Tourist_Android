package com.sza.tourist.domain.usecase

import com.google.gson.Gson
import com.sza.tourist.core.util.rethrowIfCancellation
import com.sza.tourist.domain.model.WearClockStyleChoice
import com.sza.tourist.domain.model.WearClockStylePayload
import com.sza.tourist.domain.model.WearEventEnvelope
import com.sza.tourist.domain.repository.WearClockStyleRepository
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
 * S3557: publishes the clock style chosen in Settings to the watch face and the watch app on every change.
 *
 * It does not wait for a connected watch: the style is state carried by a Data Item, which the Data Layer
 * delivers on reconnect, so a choice made while the watch is away must still be put rather than dropped.
 *
 * Trimmed to the kit (TOURST-0133): FastMediaSorter combines its launcher's clock dial and wallpaper settings
 * and gates the publisher on its Wear-companion switch. This product has neither, so the style is the three
 * choices of [WearClockStyleChoice], published whenever the Data Layer accepts the item; the keys the launcher
 * would fill stay absent and read on the watch as its own defaults.
 */
class PushWearClockStyleUseCase @Inject constructor(
    private val wearableRepository: WearableDataLayerRepository,
    private val gson: Gson,
    private val clockStyleRepository: WearClockStyleRepository,
) {

    fun observeAndPush(scope: CoroutineScope): Job = scope.launch {
        observeStyle()
            // The collector lives for the whole process; a throw escaping it would reach the default
            // uncaught-exception handler, a process-wide surface this feature must not take down.
            .catch { Timber.w(it, "Wear clock style: style stream failed") }
            .collectLatest { style ->
                push(style).onFailure { Timber.w(it, "Wear clock style not pushed") }
            }
    }

    // Debounced so a quick run of picks costs one Data Layer sync; only the value the owner settles on is sent.
    @OptIn(FlowPreview::class)
    private fun observeStyle(): Flow<WearClockStylePayload> = clockStyleRepository.observe()
        .debounce(DEBOUNCE_MS)
        .distinctUntilChanged()
        .map { it.toPayload() }

    private suspend fun push(style: WearClockStylePayload): Result<Unit> = runCatching {
        val sentAt = System.currentTimeMillis()
        val payloadBytes = gson.toJson(style.copy(sentAt = sentAt)).toByteArray(Charsets.UTF_8)
        val envelope = WearEventEnvelope(
            eventType = WearDataLayerPaths.EVENT_CLOCK_STYLE,
            sentAt = sentAt,
            data = payloadBytes,
        )
        wearableRepository.putEnvelopeDataItem(WearDataLayerPaths.CLOCK_STYLE, envelope)
    }.onFailure { it.rethrowIfCancellation() }

    private fun WearClockStyleChoice.toPayload() = WearClockStylePayload(
        secondsVisible = secondsVisible,
        dialTypeface = typeface.wireName,
        animationPalette = palette.name,
    )

    private companion object {
        const val DEBOUNCE_MS = 300L
    }
}

package com.sza.tourist.service

import com.sza.tourist.core.di.ApplicationScope
import com.sza.tourist.core.util.rethrowIfCancellation
import com.sza.tourist.data.wear.WatchBatteryReportCodec
import com.sza.tourist.domain.repository.WatchBatteryReportRepository
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.launch
import timber.log.Timber
import javax.inject.Inject

/**
 * S5265: decodes and persists the paired watch's battery telemetry Data Item.
 *
 * Extracted as a collaborator to keep [PhoneWearListenerService] within complexity limits
 * and ensure DataStore persistence outlives the service callback.
 */
class WearWatchBatteryReceiver @Inject constructor(
    private val repository: WatchBatteryReportRepository,
    @ApplicationScope private val applicationScope: CoroutineScope
) {

    fun handle(payload: ByteArray) {
        val report = WatchBatteryReportCodec.decodeEnvelope(payload)
        if (report == null) {
            Timber.w("Dropped an unreadable watch battery packet")
            return
        }
        applicationScope.launch {
            runCatching { repository.save(report) }
                .onFailure { error ->
                    error.rethrowIfCancellation()
                    Timber.w(error, "Failed to persist watch battery report")
                }
        }
    }
}

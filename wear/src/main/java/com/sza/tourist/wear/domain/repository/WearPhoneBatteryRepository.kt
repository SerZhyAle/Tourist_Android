package com.sza.tourist.wear.domain.repository

import com.sza.tourist.wear.domain.model.PhoneBatteryReport
import kotlinx.coroutines.flow.Flow

/**
 * S3764 / S3990: the last battery report the phone published, which the watch face's style
 * provider and battery slot read. Null until the phone sends one.
 */
interface WearPhoneBatteryRepository {
    val report: Flow<PhoneBatteryReport?>

    suspend fun save(report: PhoneBatteryReport)

    companion object {
        const val STALE_AFTER_MS = 60L * 60L * 1000L
    }
}

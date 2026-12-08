package com.sza.tourist.domain.repository

import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Job

/**
 * S3764 / S3990 / S5265: how this phone publishes its battery charge and runtime snapshot to the watch.
 */
interface PhoneBatteryReportSender {
    fun observeAndPush(scope: CoroutineScope): Job

    /** S5265: pushes the current battery snapshot immediately when the watch requests an update. */
    suspend fun pushNow()
}

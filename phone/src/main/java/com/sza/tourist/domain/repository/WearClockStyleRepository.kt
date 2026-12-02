package com.sza.tourist.domain.repository

import com.sza.tourist.domain.model.WearClockStyleChoice
import kotlinx.coroutines.flow.Flow

/** S3557 / TOURST-0133: the phone's record of the clock style picked for the watch face and the watch app. */
interface WearClockStyleRepository {

    /** Emits the current choice and every later change; nothing chosen yet reads as [WearClockStyleChoice.DEFAULT]. */
    fun observe(): Flow<WearClockStyleChoice>

    /** Applies [transform] to the stored choice, so one picker row never overwrites another's value. */
    suspend fun update(transform: (WearClockStyleChoice) -> WearClockStyleChoice)
}

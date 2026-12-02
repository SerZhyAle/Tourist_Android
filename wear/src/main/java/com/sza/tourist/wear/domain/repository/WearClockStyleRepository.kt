package com.sza.tourist.wear.domain.repository

import com.sza.tourist.wear.domain.model.WearClockStyle
import kotlinx.coroutines.flow.Flow

/**
 * S3557: the last clock style the phone published, which the app backdrop and the watch face's style
 * complication read. Emits [WearClockStyle.DEFAULT] until the phone sends one.
 */
interface WearClockStyleRepository {
    val style: Flow<WearClockStyle>

    suspend fun save(style: WearClockStyle)
}

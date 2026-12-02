package com.sza.tourist.wear.domain.repository

import com.sza.tourist.wear.domain.model.WearFaceSlots
import kotlinx.coroutines.flow.Flow

/**
 * S3558: the last watch-face slot choices the phone published, which the six slot providers read.
 * Emits [WearFaceSlots.DEFAULT] (TOURST-0133) until the phone sends one.
 */
interface WearFaceSlotsRepository {
    val slots: Flow<WearFaceSlots>

    suspend fun save(slots: WearFaceSlots)
}

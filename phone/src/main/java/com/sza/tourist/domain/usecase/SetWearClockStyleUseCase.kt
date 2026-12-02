package com.sza.tourist.domain.usecase

import com.sza.tourist.domain.model.WearClockPalette
import com.sza.tourist.domain.model.WearClockTypeface
import com.sza.tourist.domain.repository.WearClockStyleRepository
import javax.inject.Inject

/**
 * S3557 / TOURST-0133: changes one part of the clock style. Only the record is written here - reaching the
 * watch is [PushWearClockStyleUseCase]'s job, which follows the record on its own.
 */
class SetWearClockStyleUseCase @Inject constructor(
    private val repository: WearClockStyleRepository,
) {
    suspend fun setTypeface(typeface: WearClockTypeface) = repository.update { it.copy(typeface = typeface) }

    suspend fun setSecondsVisible(visible: Boolean) = repository.update { it.copy(secondsVisible = visible) }

    suspend fun setPalette(palette: WearClockPalette) = repository.update { it.copy(palette = palette) }
}

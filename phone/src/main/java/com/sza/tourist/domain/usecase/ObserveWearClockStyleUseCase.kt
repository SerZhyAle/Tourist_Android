package com.sza.tourist.domain.usecase

import com.sza.tourist.domain.model.WearClockStyleChoice
import com.sza.tourist.domain.repository.WearClockStyleRepository
import kotlinx.coroutines.flow.Flow
import javax.inject.Inject

/** S3557 / TOURST-0133: the clock style picked for the watch, live. */
class ObserveWearClockStyleUseCase @Inject constructor(
    private val repository: WearClockStyleRepository,
) {
    operator fun invoke(): Flow<WearClockStyleChoice> = repository.observe()
}

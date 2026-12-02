package com.sza.tourist.wear.domain.usecase

import com.sza.tourist.wear.domain.model.WearAppId
import com.sza.tourist.wear.domain.repository.WearPreferencesRepository
import javax.inject.Inject

/**
 * S3116: records which mini-program was opened last, for the home row that offers it again.
 *
 * The only writer of that preference. A program is reached from the Apps list, the last-program
 * row, an ongoing notification and an external launch intent - the navigation host calls this once
 * for all of them (strategic ADR-1).
 */
class RecordLastUsedAppUseCase @Inject constructor(
    private val preferencesRepository: WearPreferencesRepository
) {

    suspend operator fun invoke(id: WearAppId) {
        preferencesRepository.setLastUsedApp(id)
    }
}

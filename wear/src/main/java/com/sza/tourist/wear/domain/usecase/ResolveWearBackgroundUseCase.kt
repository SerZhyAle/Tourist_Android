package com.sza.tourist.wear.domain.usecase

import com.sza.tourist.wear.domain.model.WearBackground
import com.sza.tourist.wear.domain.model.WearBackgroundMode
import com.sza.tourist.wear.domain.repository.WearPreferencesRepository
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.map
import javax.inject.Inject

/**
 * S2000: the single place that turns the stored [WearBackgroundMode] into one [WearBackground] answer.
 *
 * Strategic 3.3.8 fixes the fallback: a mode of [WearBackgroundMode.IMAGE] with no usable picture
 * draws the branded animation rather than nothing. Tourist has no phone-companion photo delivery or
 * clock-style sync, so [WearBackgroundMode.IMAGE] and [WearBackgroundMode.FOLLOW_PHONE] both resolve
 * to [WearBackground.BrandedAnimation].
 */
class ResolveWearBackgroundUseCase @Inject constructor(
    private val preferencesRepository: WearPreferencesRepository
) {

    operator fun invoke(): Flow<WearBackground> =
        preferencesRepository.backgroundMode.map { mode -> resolve(mode) }

    private fun resolve(mode: WearBackgroundMode): WearBackground = when (mode) {
        WearBackgroundMode.BRANDED_ANIMATION,
        WearBackgroundMode.FOLLOW_PHONE,
        WearBackgroundMode.IMAGE -> WearBackground.BrandedAnimation
        WearBackgroundMode.BRANDED_STILL -> WearBackground.BrandedStill
        WearBackgroundMode.NONE -> WearBackground.None
    }
}

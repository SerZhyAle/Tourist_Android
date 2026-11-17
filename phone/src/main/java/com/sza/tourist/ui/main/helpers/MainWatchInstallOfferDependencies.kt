package com.sza.tourist.ui.main.helpers

import com.sza.tourist.core.di.IoDispatcher
import com.sza.tourist.domain.usecase.FindWatchInstallOfferUseCase
import com.sza.tourist.domain.usecase.OpenWatchAppOnWatchUseCase
import com.sza.tourist.domain.usecase.OpenWatchFaceOnWatchUseCase
import kotlinx.coroutines.CoroutineDispatcher
import javax.inject.Inject

/**
 * S4012: what [MainWatchInstallOfferManager] needs, injected as one unit. The IO dispatcher is
 * injected rather than hardcoded so a test can replace it.
 */
class MainWatchInstallOfferDependencies @Inject constructor(
    val findOffer: FindWatchInstallOfferUseCase,
    val openWatchApp: OpenWatchAppOnWatchUseCase,
    val openWatchFace: OpenWatchFaceOnWatchUseCase,
    @IoDispatcher val ioDispatcher: CoroutineDispatcher,
)

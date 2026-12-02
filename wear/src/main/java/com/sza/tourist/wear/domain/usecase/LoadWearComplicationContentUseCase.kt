package com.sza.tourist.wear.domain.usecase

import com.sza.tourist.wear.domain.capability.WearRestrictedCapabilities
import com.sza.tourist.wear.domain.catalog.WearAppCatalog
import com.sza.tourist.wear.domain.model.WearComplicationContent
import com.sza.tourist.wear.domain.model.WearComplicationKind
import com.sza.tourist.wear.domain.model.WearLaunchTarget
import javax.inject.Inject

/**
 * S2047: resolves complication content for a kit launch complication from [WearAppCatalog].
 *
 * Returns [WearComplicationContent.Empty] when the current variant withholds the requested program.
 */
class LoadWearComplicationContentUseCase @Inject constructor(
    private val capabilities: WearRestrictedCapabilities
) {
    suspend operator fun invoke(kind: WearComplicationKind): WearComplicationContent {
        val available = WearAppCatalog.apps(capabilities).any { it.id == kind.appId }
        return if (available) {
            WearComplicationContent.ProgramLaunch(
                kind = kind,
                launchTarget = WearLaunchTarget.Destination(kind.destinationId)
            )
        } else {
            WearComplicationContent.Empty
        }
    }
}

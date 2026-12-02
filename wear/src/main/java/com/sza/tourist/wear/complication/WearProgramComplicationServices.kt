package com.sza.tourist.wear.complication

import com.sza.tourist.wear.domain.model.WearComplicationKind
import dagger.hilt.android.AndroidEntryPoint

/** S2047: Wear OS complication data source that opens the Tourist dashboard. */
@AndroidEntryPoint
class WearTouristComplicationService : BaseWearComplicationService() {
    override val kind: WearComplicationKind = WearComplicationKind.TOURIST
}

/** S2047: Wear OS complication data source that opens the Water flashlight. */
@AndroidEntryPoint
class WearWaterFlashlightComplicationService : BaseWearComplicationService() {
    override val kind: WearComplicationKind = WearComplicationKind.WATER_FLASHLIGHT
}

/** S2047: Wear OS complication data source that opens the SOS signal. */
@AndroidEntryPoint
class WearSosComplicationService : BaseWearComplicationService() {
    override val kind: WearComplicationKind = WearComplicationKind.SOS
}

/** S2047: Wear OS complication data source that opens the Stopwatch. */
@AndroidEntryPoint
class WearStopwatchComplicationService : BaseWearComplicationService() {
    override val kind: WearComplicationKind = WearComplicationKind.STOPWATCH
}

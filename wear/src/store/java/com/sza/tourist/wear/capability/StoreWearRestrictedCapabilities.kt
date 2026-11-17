package com.sza.tourist.wear.capability

import com.sza.tourist.wear.domain.capability.WearRestrictedCapabilities
import javax.inject.Inject

/**
 * S2486: the answers for the edition Play distributes.
 *
 * `store` is the build that goes through the store, so every capability the review refuses is withheld
 * here - in the release AND in the debug build, because the predicate is about the distribution channel and
 * a debug build of this variant is the same product one step earlier. Keeping a debug carve-out would mean
 * the shipped answer is never the one exercised during development.
 *
 * Owner decision 4.3 of 2026-10-25 (S0008), narrowed on 2026-11-14 (S0064): the Tourist dashboard, SOS
 * and the water flashlight are offered; the dashboard's body-sensor readings are withheld.
 */
class StoreWearRestrictedCapabilities @Inject constructor() : WearRestrictedCapabilities {

    /**
     * S2812: the store build leaves the system shade alone. Lock task mode is screen pinning for an
     * ordinary app, and a hike kit matches none of the uses Play admits for it.
     */
    override val locksSystemShade: Boolean = false

    /**
     * S0064 (owner, 2026-11-14, reversing S0008 decision 4.3 for the dashboard): offered. The dashboard
     * reads steps, cadence and a foreground location fix, so the shared manifest declares
     * `ACTIVITY_RECOGNITION` and the location pair; each is a Play Console declaration and a review item.
     */
    override val offersHealthFeatures: Boolean = true

    /**
     * S0064 (owner, 2026-11-14): withheld. No heart rate and no body temperature in the store edition, so
     * `BODY_SENSORS` and `health.READ_HEART_RATE` stay removed from its manifest.
     */
    override val offersBodySensorReadings: Boolean = false

    /**
     * Owner decision 4.3: offered. The touch lock is the product's signature; the Wear OS review items
     * WO-V3 and WO-V13 are a known risk the owner accepted. See [WearRestrictedCapabilities].
     */
    override val offersScreenTakeoverPrograms: Boolean = true
}

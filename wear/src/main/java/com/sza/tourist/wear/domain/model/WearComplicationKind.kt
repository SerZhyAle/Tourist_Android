package com.sza.tourist.wear.domain.model

/**
 * S2047: enumeration of supported Wear OS launch complication data sources for the Tourist kit.
 *
 * Each value binds one kit program to its complication service and launch destination so a
 * watch-face slot can open any program directly from the system complication picker.
 */
enum class WearComplicationKind(
    val appId: WearAppId,
    val destinationId: WearDestinationId
) {
    TOURIST(WearAppId.TOURIST, WearDestinationId.TOURIST),
    WATER_FLASHLIGHT(WearAppId.WATER_FLASHLIGHT, WearDestinationId.WATER_FLASHLIGHT),
    SOS(WearAppId.SOS, WearDestinationId.SOS),
    STOPWATCH(WearAppId.STOPWATCH, WearDestinationId.STOPWATCH)
}

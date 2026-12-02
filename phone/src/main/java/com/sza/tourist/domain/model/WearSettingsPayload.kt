package com.sza.tourist.domain.model

import com.google.gson.annotations.SerializedName

/**
 * Payload for pushing the phone's settings that the watch mirrors, phone to watch.
 * Fields mirror the setters in WearPreferencesRepository on the watch side.
 *
 * S1631: keys pinned - the watch reads this contract by its real field names.
 *
 * Trimmed to the fields this product pushes: [unitSystem] and [powerSavingTrigger].
 * FastMediaSorter's payload carries additional sorter-wide fields of its Wear companion screen
 * plus the timestamps and capability maps of the two-way exchange (S2093); none of those surfaces
 * exist here.
 */
data class WearSettingsPayload(
    // S2731: name of the phone's UnitSystem. Nullable for the S1781 reason - a phone that predates it
    // omits the key, and only a nullable field lets the watch keep its own stored value instead of
    // reading the absence as a system choice the owner never made.
    @SerializedName("unitSystem") val unitSystem: String? = null,
    // S2536: name of the phone's PowerSavingTrigger. Each device judges its own charge locally,
    // so only the threshold choice crosses the wire.
    @SerializedName("powerSavingTrigger") val powerSavingTrigger: String? = null,
)

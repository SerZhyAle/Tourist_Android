package com.sza.tourist.wear.ui.settings

import com.sza.tourist.wear.domain.model.PowerSavingTrigger
import com.sza.tourist.wear.domain.model.WearBackgroundMode
import com.sza.tourist.wear.domain.model.WearColorScheme
import com.sza.tourist.wear.domain.model.WearViewMode

/**
 * UI state for the watch Settings screens.
 */
data class SettingsUiState(
    val isLoading: Boolean = true,
    val viewMode: WearViewMode = WearViewMode.LIST,
    val keepScreenAwakeOutsidePlayers: Boolean = false,
    val isAutoRotationEnabled: Boolean = false,
    val hasAutoRotationSensor: Boolean = false,
    /** S2250: disable visual transition and decorative animations across the Wear OS app. */
    val isAnimationsDisabled: Boolean = false,
    /** S2536: the charge at which this watch quietens itself. Judged locally, never sent as a verdict. */
    val powerSavingTrigger: PowerSavingTrigger = PowerSavingTrigger.DEFAULT,
    val backgroundMode: WearBackgroundMode = WearBackgroundMode.BRANDED_ANIMATION,
    /** S2522: the scheme the interface is drawn in. The default reproduces today's appearance. */
    val colorScheme: WearColorScheme = WearColorScheme.DEFAULT,
    /** FMSAND-5668: true when the watch Tourist dashboard uses the standalone Day hike preset. */
    val touristDayHikePresetEnabled: Boolean = false,
)

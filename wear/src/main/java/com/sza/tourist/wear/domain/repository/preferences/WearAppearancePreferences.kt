package com.sza.tourist.wear.domain.repository.preferences

import com.sza.tourist.wear.domain.model.PowerSavingTrigger
import com.sza.tourist.wear.domain.model.UnitSystem
import com.sza.tourist.wear.domain.model.WearBackgroundMode
import com.sza.tourist.wear.domain.model.WearColorScheme
import com.sza.tourist.wear.domain.model.WearViewMode
import kotlinx.coroutines.flow.Flow

/** How the app reads appearance and shell values: backdrop, colour scheme, view mode, keep-awake, rotation, onboarding, and units. */
interface WearAppearancePreferences {

    /**
     * S1949 / TOURST-0131: view mode of the watch program list and settings grid.
     */
    val viewMode: Flow<WearViewMode>
    suspend fun setViewMode(mode: WearViewMode)

    /**
     * S2095 / TOURST-0131: hold the watch screen on across every screen while enabled.
     */
    val keepScreenAwakeOutsidePlayers: Flow<Boolean>
    suspend fun setKeepScreenAwakeOutsidePlayers(enabled: Boolean)

    /**
     * S4102 / TOURST-0131: watch screen auto-rotation setting. Default: false.
     */
    val isAutoRotationEnabled: Flow<Boolean>
    suspend fun setAutoRotationEnabled(enabled: Boolean)

    /**
     * S3186 / TOURST-0131: whether the first-run welcome and permission walk has finished.
     */
    val onboardingCompleted: Flow<Boolean>
    suspend fun setOnboardingCompleted(completed: Boolean)

    /**
     * S2000 / S3362: the watch backdrop mode; absent or unreadable resolves to the variant default.
     */
    val backgroundMode: Flow<WearBackgroundMode>
    suspend fun setBackgroundMode(mode: WearBackgroundMode)

    /**
     * S2522: the colour scheme the watch interface is drawn in; absent or unknown resolves to [WearColorScheme.DEFAULT].
     */
    val colorScheme: Flow<WearColorScheme>
    suspend fun setColorScheme(scheme: WearColorScheme)

    /**
     * S2731: measurement system inherited from the phone companion. Read by the Tourist dashboard and the
     * clock formatter; written only by the phone's settings push.
     */
    val unitSystem: Flow<UnitSystem>
    suspend fun setUnitSystem(system: UnitSystem)

    /**
     * S2250 / TOURST-0140: disable visual transition and decorative animations on the watch.
     */
    val isAnimationsDisabled: Flow<Boolean>
    suspend fun setAnimationsDisabled(disabled: Boolean)

    /**
     * S2536 / TOURST-0140: battery threshold at which the watch enters power saving on its own.
     */
    val powerSavingTrigger: Flow<PowerSavingTrigger>
    suspend fun setPowerSavingTrigger(trigger: PowerSavingTrigger)
}

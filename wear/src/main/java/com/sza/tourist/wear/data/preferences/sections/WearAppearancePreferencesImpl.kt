package com.sza.tourist.wear.data.preferences.sections

import androidx.datastore.preferences.core.edit
import com.sza.tourist.wear.data.preferences.WearPreferenceKeys
import com.sza.tourist.wear.data.preferences.WearPreferenceSection
import com.sza.tourist.wear.data.preferences.WearSettingsDataStore
import com.sza.tourist.wear.domain.capability.WearAppearanceDefaults
import com.sza.tourist.wear.domain.model.PowerSavingTrigger
import com.sza.tourist.wear.domain.model.UnitSystem
import com.sza.tourist.wear.domain.model.WearBackgroundMode
import com.sza.tourist.wear.domain.model.WearColorScheme
import com.sza.tourist.wear.domain.model.WearViewMode
import com.sza.tourist.wear.domain.repository.preferences.WearAppearancePreferences
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.map
import javax.inject.Inject
import javax.inject.Singleton

/**
 * Appearance and shell preferences carried by Tourist: view mode (TOURST-0131), keep screen on (S2095),
 * auto-rotation (S4102), first-run onboarding state (S3186), watch backdrop mode (S2000 / S3362),
 * colour scheme (S2522 / TOURST-0139), unit system (S2731), disable animations (S2250), and
 * power-saving trigger (S2536).
 */
@Singleton
class WearAppearancePreferencesImpl @Inject constructor(
    settings: WearSettingsDataStore,
    private val appearanceDefaults: WearAppearanceDefaults
) : WearPreferenceSection(settings), WearAppearancePreferences {

    override val viewMode: Flow<WearViewMode> = store.data.map { prefs ->
        WearViewMode.fromNameOrDefault(prefs[WearPreferenceKeys.VIEW_MODE])
    }

    override suspend fun setViewMode(mode: WearViewMode) {
        store.edit { prefs ->
            prefs[WearPreferenceKeys.VIEW_MODE] = mode.name
        }
    }

    override val keepScreenAwakeOutsidePlayers: Flow<Boolean> = store.data.map { prefs ->
        prefs[WearPreferenceKeys.KEEP_SCREEN_AWAKE] ?: false
    }

    override suspend fun setKeepScreenAwakeOutsidePlayers(enabled: Boolean) {
        store.edit { prefs ->
            prefs[WearPreferenceKeys.KEEP_SCREEN_AWAKE] = enabled
        }
    }

    override val isAutoRotationEnabled: Flow<Boolean> = store.data.map { prefs ->
        prefs[WearPreferenceKeys.AUTO_ROTATION_ENABLED] ?: false
    }

    override suspend fun setAutoRotationEnabled(enabled: Boolean) {
        store.edit { prefs ->
            prefs[WearPreferenceKeys.AUTO_ROTATION_ENABLED] = enabled
        }
    }

    override val onboardingCompleted: Flow<Boolean> = store.data.map { prefs ->
        prefs[WearPreferenceKeys.ONBOARDING_COMPLETED] ?: false
    }

    override suspend fun setOnboardingCompleted(completed: Boolean) {
        store.edit { prefs ->
            prefs[WearPreferenceKeys.ONBOARDING_COMPLETED] = completed
        }
    }

    override val backgroundMode: Flow<WearBackgroundMode> = store.data.map { prefs ->
        val stored = prefs[WearPreferenceKeys.BACKGROUND_MODE]
        WearBackgroundMode.entries.firstOrNull { it.name == stored }
            ?: appearanceDefaults.startingBackgroundMode
    }

    override suspend fun setBackgroundMode(mode: WearBackgroundMode) {
        store.edit { prefs ->
            prefs[WearPreferenceKeys.BACKGROUND_MODE] = mode.name
        }
    }

    // S2522: an absent value reads as the dark scheme, which is what the watch already looked like, so
    // installing this update does not repaint the watch of an owner who never opens the setting.
    override val colorScheme: Flow<WearColorScheme> = store.data.map { prefs ->
        WearColorScheme.fromNameOrDefault(prefs[WearPreferenceKeys.COLOR_SCHEME])
    }

    override suspend fun setColorScheme(scheme: WearColorScheme) {
        store.edit { prefs ->
            prefs[WearPreferenceKeys.COLOR_SCHEME] = scheme.name
        }
    }

    override val unitSystem: Flow<UnitSystem> = store.data.map { prefs ->
        UnitSystem.fromNameOrDefault(prefs[WearPreferenceKeys.WEAR_UNIT_SYSTEM])
    }

    override suspend fun setUnitSystem(system: UnitSystem) {
        store.edit { prefs ->
            prefs[WearPreferenceKeys.WEAR_UNIT_SYSTEM] = system.name
        }
    }

    override val isAnimationsDisabled: Flow<Boolean> = store.data.map { prefs ->
        prefs[WearPreferenceKeys.WEAR_DISABLE_ANIMATIONS] ?: false
    }

    override suspend fun setAnimationsDisabled(disabled: Boolean) {
        store.edit { prefs ->
            prefs[WearPreferenceKeys.WEAR_DISABLE_ANIMATIONS] = disabled
        }
    }

    override val powerSavingTrigger: Flow<PowerSavingTrigger> = store.data.map { prefs ->
        PowerSavingTrigger.fromNameOrDefault(prefs[WearPreferenceKeys.WEAR_POWER_SAVING_TRIGGER])
    }

    override suspend fun setPowerSavingTrigger(trigger: PowerSavingTrigger) {
        store.edit { prefs ->
            prefs[WearPreferenceKeys.WEAR_POWER_SAVING_TRIGGER] = trigger.name
        }
    }
}

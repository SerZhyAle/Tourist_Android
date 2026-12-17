package com.sza.tourist.wear.domain.usecase

import com.sza.tourist.wear.domain.model.PowerSavingTrigger
import com.sza.tourist.wear.domain.model.UnitSystem
import com.sza.tourist.wear.domain.model.WearAppId
import com.sza.tourist.wear.domain.model.WearBackgroundMode
import com.sza.tourist.wear.domain.model.WearColorScheme
import com.sza.tourist.wear.domain.model.WearViewMode
import com.sza.tourist.wear.domain.repository.WearPreferencesRepository
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.MutableStateFlow

/**
 * An in-memory [WearPreferencesRepository] for the unit tests.
 *
 * In FastMediaSorter this fake sits at the bottom of `ApplyWearSettingsUseCaseTest.kt` and implements the
 * whole preference surface of that product. This product's surface is the backdrop mode, colour scheme,
 * view mode, keep-awake, auto-rotation, onboarding completion, the unit system, the stopwatch, the Tourist
 * trip and the last opened program, so the fake is its own small file, shared by every test that needs a store.
 */
internal class FakeWearPreferencesRepository : WearPreferencesRepository {

    private val viewModeFlow = MutableStateFlow(WearViewMode.LIST)
    private val keepAwakeFlow = MutableStateFlow(false)
    private val autoRotationFlow = MutableStateFlow(false)
    private val onboardingFlow = MutableStateFlow(false)
    private val background = MutableStateFlow(WearBackgroundMode.BRANDED_ANIMATION)
    private val scheme = MutableStateFlow(WearColorScheme.DEFAULT)
    private val unit = MutableStateFlow(UnitSystem.DEFAULT)
    private val participantCount = MutableStateFlow(1)
    private val lastResult = MutableStateFlow<String?>(null)
    private val session = MutableStateFlow<String?>(null)
    private val trip = MutableStateFlow<String?>(null)
    private val hiking = MutableStateFlow<String?>(null)
    private val lastApp = MutableStateFlow<WearAppId?>(null)
    private val animationsDisabledFlow = MutableStateFlow(false)
    private val powerSavingTriggerFlow = MutableStateFlow(PowerSavingTrigger.DEFAULT)

    /** The value a reader of the store would see now. */
    val viewModeValue: WearViewMode get() = viewModeFlow.value
    val keepScreenAwakeValue: Boolean get() = keepAwakeFlow.value
    val autoRotationValue: Boolean get() = autoRotationFlow.value
    val onboardingCompletedValue: Boolean get() = onboardingFlow.value
    val backgroundModeValue: WearBackgroundMode get() = background.value
    val colorSchemeValue: WearColorScheme get() = scheme.value
    val unitSystemValue: UnitSystem get() = unit.value
    val isAnimationsDisabledValue: Boolean get() = animationsDisabledFlow.value
    val powerSavingTriggerValue: PowerSavingTrigger get() = powerSavingTriggerFlow.value
    val touristTripValue: String? get() = trip.value
    val hikingSnapshotValue: String? get() = hiking.value
    val lastUsedAppValue: WearAppId? get() = lastApp.value

    override val viewMode: Flow<WearViewMode> = viewModeFlow
    override suspend fun setViewMode(mode: WearViewMode) {
        viewModeFlow.value = mode
    }

    override val keepScreenAwakeOutsidePlayers: Flow<Boolean> = keepAwakeFlow
    override suspend fun setKeepScreenAwakeOutsidePlayers(enabled: Boolean) {
        keepAwakeFlow.value = enabled
    }

    override val isAutoRotationEnabled: Flow<Boolean> = autoRotationFlow
    override suspend fun setAutoRotationEnabled(enabled: Boolean) {
        autoRotationFlow.value = enabled
    }

    override val onboardingCompleted: Flow<Boolean> = onboardingFlow
    override suspend fun setOnboardingCompleted(completed: Boolean) {
        onboardingFlow.value = completed
    }

    override val backgroundMode: Flow<WearBackgroundMode> = background
    override suspend fun setBackgroundMode(mode: WearBackgroundMode) {
        background.value = mode
    }

    override val colorScheme: Flow<WearColorScheme> = scheme
    override suspend fun setColorScheme(scheme: WearColorScheme) {
        this.scheme.value = scheme
    }

    override val unitSystem: Flow<UnitSystem> = unit
    override suspend fun setUnitSystem(system: UnitSystem) {
        unit.value = system
    }

    override val stopwatchParticipantCount: Flow<Int> = participantCount
    override suspend fun setStopwatchParticipantCount(count: Int) {
        participantCount.value = count
    }

    override val stopwatchLastResult: Flow<String?> = lastResult
    override suspend fun setStopwatchLastResult(value: String?) {
        lastResult.value = value
    }

    override val stopwatchSession: Flow<String?> = session
    override suspend fun setStopwatchSession(value: String?) {
        session.value = value
    }

    override val touristTrip: Flow<String?> = trip
    override suspend fun setTouristTrip(value: String?) {
        trip.value = value
    }

    override val hikingSnapshot: Flow<String?> = hiking
    override suspend fun setHikingSnapshot(value: String?) {
        hiking.value = value
    }

    override val lastUsedApp: Flow<WearAppId?> = lastApp
    override suspend fun setLastUsedApp(id: WearAppId) {
        lastApp.value = id
    }

    override val isAnimationsDisabled: Flow<Boolean> = animationsDisabledFlow
    override suspend fun setAnimationsDisabled(disabled: Boolean) {
        animationsDisabledFlow.value = disabled
    }

    override val powerSavingTrigger: Flow<PowerSavingTrigger> = powerSavingTriggerFlow
    override suspend fun setPowerSavingTrigger(trigger: PowerSavingTrigger) {
        powerSavingTriggerFlow.value = trigger
    }
}

package com.sza.tourist.wear.ui.settings

import android.content.Context
import android.content.pm.PackageManager
import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import com.sza.tourist.wear.domain.model.PowerSavingTrigger
import com.sza.tourist.wear.domain.model.WearBackgroundMode
import com.sza.tourist.wear.domain.model.WearColorScheme
import com.sza.tourist.wear.domain.model.WearViewMode
import com.sza.tourist.wear.domain.repository.WearPreferencesRepository
import com.sza.tourist.wear.domain.repository.WearTouristTileConfigRepository
import com.sza.tourist.wear.domain.tourist.WearTouristTilePreset
import dagger.hilt.android.lifecycle.HiltViewModel
import dagger.hilt.android.qualifiers.ApplicationContext
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.map
import kotlinx.coroutines.launch
import javax.inject.Inject

private const val INDEX_VIEW_MODE = 0
private const val INDEX_KEEP_AWAKE = 1
private const val INDEX_AUTO_ROTATION = 2
private const val INDEX_BACKGROUND_MODE = 3
private const val INDEX_COLOR_SCHEME = 4
private const val INDEX_DISABLE_ANIMATIONS = 5
private const val INDEX_POWER_SAVING_TRIGGER = 6
private const val INDEX_TOURIST_DAY_HIKE_PRESET = 7

/**
 * ViewModel for the watch Settings screens (Screen, Other, and root destination list).
 */
@HiltViewModel
class SettingsViewModel @Inject constructor(
    @ApplicationContext context: Context,
    private val preferencesRepository: WearPreferencesRepository,
    private val touristTileConfigRepository: WearTouristTileConfigRepository,
) : ViewModel() {

    private val hasAccelerometer =
        context.packageManager.hasSystemFeature(PackageManager.FEATURE_SENSOR_ACCELEROMETER)

    private val _uiState = MutableStateFlow(
        SettingsUiState(hasAutoRotationSensor = hasAccelerometer)
    )
    val uiState: StateFlow<SettingsUiState> = _uiState.asStateFlow()

    init {
        viewModelScope.launch {
            touristTileConfigRepository.ensureLoaded()
        }
        loadSettings()
    }

    fun destinationsFor(hasPermissionRows: Boolean): List<String> =
        SettingsDestinationCatalog.destinations(
            hasPermissionRows = hasPermissionRows
        )

    private fun settingsSources(): List<Flow<Any>> = listOf(
        preferencesRepository.viewMode,
        preferencesRepository.keepScreenAwakeOutsidePlayers,
        preferencesRepository.isAutoRotationEnabled,
        preferencesRepository.backgroundMode,
        preferencesRepository.colorScheme,
        preferencesRepository.isAnimationsDisabled,
        preferencesRepository.powerSavingTrigger,
        touristTileConfigRepository.config.map { it.activePreset == WearTouristTilePreset.DAY_HIKE },
    )

    private fun loadSettings() {
        viewModelScope.launch {
            combine(settingsSources()) { values ->
                val viewMode = values[INDEX_VIEW_MODE] as WearViewMode
                val keepAwake = values[INDEX_KEEP_AWAKE] as Boolean
                val autoRotation = values[INDEX_AUTO_ROTATION] as Boolean
                val background = values[INDEX_BACKGROUND_MODE] as WearBackgroundMode
                val colorScheme = values[INDEX_COLOR_SCHEME] as WearColorScheme
                val disableAnimations = values[INDEX_DISABLE_ANIMATIONS] as Boolean
                val powerSaving = values[INDEX_POWER_SAVING_TRIGGER] as PowerSavingTrigger
                val touristDayHikePreset = values[INDEX_TOURIST_DAY_HIKE_PRESET] as Boolean
                _uiState.value.copy(
                    viewMode = viewMode,
                    keepScreenAwakeOutsidePlayers = keepAwake,
                    isAutoRotationEnabled = autoRotation,
                    hasAutoRotationSensor = hasAccelerometer,
                    backgroundMode = background,
                    colorScheme = colorScheme,
                    isAnimationsDisabled = disableAnimations,
                    powerSavingTrigger = powerSaving,
                    touristDayHikePresetEnabled = touristDayHikePreset,
                    isLoading = false
                )
            }.collect { combinedState ->
                _uiState.value = combinedState
            }
        }
    }

    fun setViewMode(mode: WearViewMode) {
        viewModelScope.launch {
            preferencesRepository.setViewMode(mode)
        }
    }

    fun toggleKeepScreenAwakeOutsidePlayers() {
        viewModelScope.launch {
            preferencesRepository.setKeepScreenAwakeOutsidePlayers(
                !_uiState.value.keepScreenAwakeOutsidePlayers
            )
        }
    }

    fun toggleAutoRotation() {
        viewModelScope.launch {
            preferencesRepository.setAutoRotationEnabled(!_uiState.value.isAutoRotationEnabled)
        }
    }

    fun toggleDisableAnimations() {
        viewModelScope.launch {
            preferencesRepository.setAnimationsDisabled(!_uiState.value.isAnimationsDisabled)
        }
    }

    /**
     * S2536: the stepper works in charge percentages, so the enum is resolved from the percentage
     * here rather than in the screen - zero is the off end of that scale and maps to
     * [PowerSavingTrigger.OFF]. An unmatched percentage would mean the screen and the enum disagreed,
     * so it resolves to OFF rather than silently picking a neighbour.
     */
    fun setPowerSavingThreshold(percent: Int) {
        val trigger = PowerSavingTrigger.entries.firstOrNull { it.thresholdPercent == percent }
            ?: PowerSavingTrigger.OFF
        viewModelScope.launch {
            preferencesRepository.setPowerSavingTrigger(trigger)
        }
    }

    fun setBackgroundMode(mode: WearBackgroundMode) {
        viewModelScope.launch {
            preferencesRepository.setBackgroundMode(mode)
        }
    }

    /** S2522: the colour scheme every screen is drawn in. */
    fun setColorScheme(scheme: WearColorScheme) {
        viewModelScope.launch {
            preferencesRepository.setColorScheme(scheme)
        }
    }

    /** FMSAND-5668: switches the watch Tourist dashboard between Day hike and All tiles. */
    fun toggleTouristDayHikePreset() {
        viewModelScope.launch {
            val target = if (_uiState.value.touristDayHikePresetEnabled) {
                WearTouristTilePreset.ALL_TILES
            } else {
                WearTouristTilePreset.DAY_HIKE
            }
            touristTileConfigRepository.setPreset(target)
        }
    }
}

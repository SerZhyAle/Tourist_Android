package com.sza.tourist.wear.ui.settings

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.hilt.navigation.compose.hiltViewModel
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.wear.compose.foundation.lazy.ScalingLazyListState
import androidx.wear.compose.foundation.lazy.items
import androidx.wear.compose.material.MaterialTheme
import androidx.wear.compose.material.PositionIndicator
import androidx.wear.compose.material.Text
import com.sza.tourist.wear.R
import com.sza.tourist.wear.domain.model.PowerSavingTrigger
import com.sza.tourist.wear.ui.common.StandardWearToggleChip
import com.sza.tourist.wear.ui.common.WearListColumn
import com.sza.tourist.wear.ui.common.WearScreenScaffold
import com.sza.tourist.wear.ui.common.WearSettingsItem
import com.sza.tourist.wear.ui.common.WearSettingsRow
import com.sza.tourist.wear.ui.common.WearSettingsStepperCell
import com.sza.tourist.wear.ui.common.packSettingsRows
import com.sza.tourist.wear.ui.common.rememberWearListState

private const val CHIPS_PER_ROW = 1

// S2536: charge percentages for the power-saving threshold stepper.
private const val POWER_SAVING_OFF_PERCENT = 0
private const val POWER_SAVING_TEN_PERCENT = 10
private const val POWER_SAVING_FIFTEEN_PERCENT = 15
private const val POWER_SAVING_TWENTY_PERCENT = 20
private const val POWER_SAVING_THIRTY_PERCENT = 30

/** Zero is the off end of the same scale, so one stepper carries the whole choice. */
private val POWER_SAVING_THRESHOLDS = intArrayOf(
    POWER_SAVING_OFF_PERCENT,
    POWER_SAVING_TEN_PERCENT,
    POWER_SAVING_FIFTEEN_PERCENT,
    POWER_SAVING_TWENTY_PERCENT,
    POWER_SAVING_THIRTY_PERCENT,
)

@Composable
fun OtherSettingsScreen(
    viewModel: SettingsViewModel = hiltViewModel(),
    listState: ScalingLazyListState = rememberWearListState(positionKey = SettingsRoutes.OTHER)
) {
    val uiState by viewModel.uiState.collectAsStateWithLifecycle()
    val items = otherSettingsItems(uiState = uiState, viewModel = viewModel)

    WearScreenScaffold(
        contentPadding = PaddingValues(0.dp),
        scrollState = listState,
        positionIndicator = { PositionIndicator(listState) }
    ) {
        Box(modifier = Modifier.fillMaxSize()) {
            val columns = CHIPS_PER_ROW
            WearListColumn(
                modifier = Modifier.fillMaxSize(),
                state = listState
            ) {
                item {
                    Text(
                        text = stringResource(R.string.settings_group_other),
                        style = MaterialTheme.typography.title2,
                        modifier = Modifier.fillMaxWidth().padding(bottom = 8.dp),
                        textAlign = TextAlign.Center
                    )
                }
                items(packSettingsRows(items, columns)) { row -> WearSettingsRow(row) }
            }
        }
    }
}

@Composable
private fun otherSettingsItems(
    uiState: SettingsUiState,
    viewModel: SettingsViewModel
): List<WearSettingsItem> {
    val disableAnimationsLabel = stringResource(R.string.pref_disable_animations)
    val autoRotationLabel = stringResource(R.string.wear_auto_rotation)
    return buildList {
        add(
            WearSettingsItem { narrow ->
                StandardWearToggleChip(
                    label = disableAnimationsLabel,
                    checked = uiState.isAnimationsDisabled,
                    onCheckedChange = { viewModel.toggleDisableAnimations() },
                    narrow = narrow
                )
            }
        )
        // S2536: immediately after the switch it is the stricter sibling of, the same neighbouring as
        // on the phone. A stepper rather than a dropdown because a six-item list on a round display
        // pushes its outer rows past the glass.
        add(stepperPowerSaving(uiState, viewModel))
        if (uiState.hasAutoRotationSensor) {
            add(
                WearSettingsItem { narrow ->
                    StandardWearToggleChip(
                        label = autoRotationLabel,
                        checked = uiState.isAutoRotationEnabled,
                        onCheckedChange = { viewModel.toggleAutoRotation() },
                        narrow = narrow
                    )
                }
            )
        }
        // FMSAND-5668: standalone Tourist preset switch (both editions offer Tourist per S0064).
        add(touristDayHikePresetRow(uiState, viewModel))
    }
}

@Composable
private fun touristDayHikePresetRow(
    uiState: SettingsUiState,
    viewModel: SettingsViewModel
): WearSettingsItem {
    val label = stringResource(R.string.wear_settings_tourist_day_hike_preset)
    return WearSettingsItem { narrow ->
        StandardWearToggleChip(
            label = label,
            checked = uiState.touristDayHikePresetEnabled,
            onCheckedChange = { viewModel.toggleTouristDayHikePreset() },
            narrow = narrow
        )
    }
}

/**
 * S2536: the charge at which the watch quietens itself. Zero reads as off rather than as "below 0",
 * so one control covers both halves of the choice and no second row appears.
 *
 * The values are percentages rather than [PowerSavingTrigger] ordinals because a stepper moves along
 * a scale - stepping through OFF, ALWAYS, 10, 15 .. would make the first two steps mean something
 * other than "less" and "more". ALWAYS is therefore not offered here; the phone's dropdown has it.
 */
@Composable
private fun stepperPowerSaving(
    uiState: SettingsUiState,
    viewModel: SettingsViewModel
): WearSettingsItem = WearSettingsItem(fullWidth = true) { _ ->
    val threshold = uiState.powerSavingTrigger.thresholdPercent ?: 0
    val label = if (threshold == 0) {
        stringResource(R.string.wear_power_saving_off)
    } else {
        stringResource(R.string.wear_power_saving_below, threshold)
    }
    WearSettingsStepperCell(
        values = POWER_SAVING_THRESHOLDS,
        currentValue = threshold,
        labelText = stringResource(R.string.wear_power_saving_title) + ": " + label,
        decreaseDescription = stringResource(R.string.wear_power_saving_decrease),
        increaseDescription = stringResource(R.string.wear_power_saving_increase),
        onValueChanged = { percent -> viewModel.setPowerSavingThreshold(percent) }
    )
}

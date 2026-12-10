package com.sza.tourist.wear.ui.settings

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.getValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.hilt.navigation.compose.hiltViewModel
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.wear.compose.foundation.lazy.ScalingLazyListState
import androidx.wear.compose.foundation.lazy.items
import androidx.wear.compose.material.LocalTextStyle
import androidx.wear.compose.material.MaterialTheme
import androidx.wear.compose.material.PositionIndicator
import com.sza.tourist.wear.R
import com.sza.tourist.wear.domain.model.WearBackgroundMode
import com.sza.tourist.wear.domain.model.WearColorScheme
import com.sza.tourist.wear.domain.model.WearViewMode
import com.sza.tourist.wear.ui.common.StandardWearToggleChip
import com.sza.tourist.wear.ui.common.WearCaptionText
import com.sza.tourist.wear.ui.common.WearFitText
import com.sza.tourist.wear.ui.common.WearListColumn
import com.sza.tourist.wear.ui.common.WearScreenScaffold
import com.sza.tourist.wear.ui.common.WearSettingsItem
import com.sza.tourist.wear.ui.common.WearSettingsRow
import com.sza.tourist.wear.ui.common.packSettingsRows
import com.sza.tourist.wear.ui.common.rememberWearListState

private val TITLE_BOTTOM_PADDING = 8.dp
private const val CHIPS_PER_ROW = 1
private const val GROUP_CAPTION_MAX_LINES = 2

@Composable
fun ScreenSettingsScreen(
    viewModel: SettingsViewModel = hiltViewModel(),
    listState: ScalingLazyListState = rememberWearListState(positionKey = SettingsRoutes.SCREEN)
) {
    val uiState by viewModel.uiState.collectAsStateWithLifecycle()
    val displayModeLabel = stringResource(R.string.screen_settings_view_mode)
    val displayModeItems = viewModeItems(displayModeLabel, uiState.viewMode, viewModel::setViewMode)
    val backgroundLabel = stringResource(R.string.wear_setting_background_mode)
    val backgroundItems = backgroundModeItems(uiState, viewModel, backgroundLabel)
    // S2522 / S3023: one radio row per color scheme.
    val colorSchemeLabel = stringResource(R.string.wear_setting_color_scheme)
    val colorSchemeItems = WearColorScheme.entries.map { scheme ->
        WearSettingsItem { narrow ->
            ColorSchemeRow(
                scheme = scheme,
                groupLabel = colorSchemeLabel,
                selected = uiState.colorScheme == scheme,
                onSelect = { viewModel.setColorScheme(scheme) },
                narrow = narrow
            )
        }
    }
    val keepAwakeItems = keepAwakeItem(uiState, viewModel)

    WearScreenScaffold(
        contentPadding = PaddingValues(0.dp),
        scrollState = listState,
        positionIndicator = { PositionIndicator(listState) }
    ) {
        // S3362: one chip per row on every watch.
        Box(modifier = Modifier.fillMaxSize()) {
            val columns = CHIPS_PER_ROW
            WearListColumn(
                modifier = Modifier.fillMaxSize(),
                state = listState
            ) {
                item {
                    WearFitText(
                        text = stringResource(R.string.screen_settings_title),
                        style = MaterialTheme.typography.title2,
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(bottom = TITLE_BOTTOM_PADDING),
                        textAlign = TextAlign.Center
                    )
                }
                items(packSettingsRows(keepAwakeItems, columns)) { row -> WearSettingsRow(row) }
                item { GroupCaption(text = displayModeLabel) }
                items(packSettingsRows(displayModeItems, columns)) { row -> WearSettingsRow(row) }
                item { GroupCaption(text = backgroundLabel) }
                items(packSettingsRows(backgroundItems, columns)) { row -> WearSettingsRow(row) }
                item { GroupCaption(text = colorSchemeLabel) }
                items(packSettingsRows(colorSchemeItems, columns)) { row -> WearSettingsRow(row) }
            }
        }
    }
}

/**
 * The standalone background modes Tourist supports (IMAGE and FOLLOW_PHONE belong to phone companion sync).
 */
@Composable
private fun backgroundModeItems(
    uiState: SettingsUiState,
    viewModel: SettingsViewModel,
    groupLabel: String
): List<WearSettingsItem> = WearBackgroundMode.entries
    .filter { mode -> mode !in PHONE_FED_BACKGROUND_MODES }
    .map { mode ->
        WearSettingsItem(fullWidth = true) { _ ->
            BackgroundModeRow(
                mode = mode,
                groupLabel = groupLabel,
                selected = uiState.backgroundMode == mode,
                onSelect = { viewModel.setBackgroundMode(mode) }
            )
        }
    }

@Composable
private fun keepAwakeItem(
    uiState: SettingsUiState,
    viewModel: SettingsViewModel
): List<WearSettingsItem> {
    val keepAwakeLabel = stringResource(R.string.screen_settings_keep_awake)
    return listOf(
        WearSettingsItem { narrow ->
            StandardWearToggleChip(
                label = keepAwakeLabel,
                checked = uiState.keepScreenAwakeOutsidePlayers,
                onCheckedChange = { viewModel.toggleKeepScreenAwakeOutsidePlayers() },
                narrow = narrow
            )
        }
    )
}

private fun viewModeItems(
    groupLabel: String,
    selectedMode: WearViewMode,
    onSelect: (WearViewMode) -> Unit
): List<WearSettingsItem> = WearViewMode.entries.map { mode ->
    WearSettingsItem { _ ->
        ViewModeRow(
            mode = mode,
            groupLabel = groupLabel,
            selected = selectedMode == mode,
            onSelect = { onSelect(mode) }
        )
    }
}

@Composable
private fun GroupCaption(text: String) {
    CompositionLocalProvider(LocalTextStyle provides MaterialTheme.typography.caption1) {
        WearCaptionText(
            text = text,
            maxLines = GROUP_CAPTION_MAX_LINES,
            modifier = Modifier.fillMaxWidth(),
            textAlign = TextAlign.Center
        )
    }
}

@Composable
private fun ViewModeRow(
    mode: WearViewMode,
    groupLabel: String,
    selected: Boolean,
    onSelect: () -> Unit
) {
    val label = stringResource(labelResFor(mode))
    StandardWearToggleChip(
        label = label,
        checked = selected,
        onCheckedChange = { if (!selected) onSelect() },
        radio = true,
        accessibilityLabel = "$groupLabel: $label"
    )
}

@Composable
private fun BackgroundModeRow(
    mode: WearBackgroundMode,
    groupLabel: String,
    selected: Boolean,
    onSelect: () -> Unit
) {
    val label = stringResource(backgroundLabelResFor(mode))
    StandardWearToggleChip(
        label = label,
        checked = selected,
        onCheckedChange = { if (!selected) onSelect() },
        radio = true,
        accessibilityLabel = "$groupLabel: $label"
    )
}

/**
 * S2522: one scheme as a radio row, in the same shape as the background rows above.
 *
 * The row is named rather than swatched: strategic 3.2 requires the option to be readable as a word,
 * without which the choice is unavailable to a screen reader and to an owner who does not tell the
 * hues apart.
 */
@Composable
private fun ColorSchemeRow(
    scheme: WearColorScheme,
    groupLabel: String,
    selected: Boolean,
    onSelect: () -> Unit,
    narrow: Boolean = false
) {
    val label = stringResource(colorSchemeLabelResFor(scheme))
    StandardWearToggleChip(
        label = label,
        checked = selected,
        onCheckedChange = { if (!selected) onSelect() },
        radio = true,
        accessibilityLabel = "$groupLabel: $label",
        narrow = narrow
    )
}

private fun colorSchemeLabelResFor(scheme: WearColorScheme): Int = when (scheme) {
    WearColorScheme.DARK -> R.string.wear_color_scheme_dark
    WearColorScheme.LIGHT -> R.string.wear_color_scheme_light
    WearColorScheme.DARK_GREEN -> R.string.wear_color_scheme_dark_green
    WearColorScheme.DARK_BLUE -> R.string.wear_color_scheme_dark_blue
    WearColorScheme.DARK_RED -> R.string.wear_color_scheme_dark_red
    WearColorScheme.LIGHT_GREEN -> R.string.wear_color_scheme_light_green
    WearColorScheme.LIGHT_BLUE -> R.string.wear_color_scheme_light_blue
    WearColorScheme.LIGHT_RED -> R.string.wear_color_scheme_light_red
}

private val PHONE_FED_BACKGROUND_MODES = setOf(WearBackgroundMode.IMAGE, WearBackgroundMode.FOLLOW_PHONE)

private fun backgroundLabelResFor(mode: WearBackgroundMode): Int = when (mode) {
    WearBackgroundMode.BRANDED_ANIMATION -> R.string.wear_background_mode_animation
    WearBackgroundMode.BRANDED_STILL -> R.string.wear_background_mode_still
    WearBackgroundMode.NONE -> R.string.wear_background_mode_none
    WearBackgroundMode.IMAGE,
    WearBackgroundMode.FOLLOW_PHONE -> R.string.wear_background_mode_none
}

private fun labelResFor(mode: WearViewMode): Int = when (mode) {
    WearViewMode.LIST -> R.string.wear_view_mode_list
    WearViewMode.GRID_2 -> R.string.wear_view_mode_grid2
    WearViewMode.GRID_3 -> R.string.wear_view_mode_grid3
}

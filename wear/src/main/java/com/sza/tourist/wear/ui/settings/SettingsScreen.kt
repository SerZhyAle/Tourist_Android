package com.sza.tourist.wear.ui.settings

import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Info
import androidx.compose.material.icons.filled.MoreHoriz
import androidx.compose.material.icons.filled.Security
import androidx.compose.material.icons.filled.Settings
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.hilt.navigation.compose.hiltViewModel
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.navigation.NavController
import androidx.wear.compose.foundation.lazy.ScalingLazyListScope
import androidx.wear.compose.foundation.lazy.ScalingLazyListState
import androidx.wear.compose.foundation.lazy.items
import androidx.wear.compose.material.Chip
import androidx.wear.compose.material.ChipDefaults
import androidx.wear.compose.material.Icon
import androidx.wear.compose.material.LocalTextStyle
import androidx.wear.compose.material.MaterialTheme
import androidx.wear.compose.material.PositionIndicator
import com.sza.tourist.wear.R
import com.sza.tourist.wear.ui.common.CenteredGridRow
import com.sza.tourist.wear.ui.common.WearCaptionText
import com.sza.tourist.wear.ui.common.WearFitText
import com.sza.tourist.wear.ui.common.WearListColumn
import com.sza.tourist.wear.ui.common.WearScreenScaffold
import com.sza.tourist.wear.ui.common.rememberWearListState
import com.sza.tourist.wear.ui.common.wearIsCompactScreen
import com.sza.tourist.wear.ui.common.wearListRowWidth
import com.sza.tourist.wear.ui.navigation.WearRoutes
import com.sza.tourist.wear.util.GridColumnFit

private const val SINGLE_COLUMN = 1
private const val MENU_LABEL_MAX_LINES = 2
private val GRID_GAP = GridColumnFit.DEFAULT_GAP_DP.dp
private val CELL_BUTTON_SIZE = GridColumnFit.DEFAULT_MIN_TARGET_DP.dp
private val CELL_ICON_SIZE = 24.dp
private val COMPACT_CHIP_PADDING = PaddingValues(horizontal = 10.dp, vertical = 6.dp)

@Composable
fun SettingsScreen(
    navController: NavController,
    listState: ScalingLazyListState = rememberWearListState(positionKey = WearRoutes.SETTINGS),
    viewModel: SettingsViewModel = hiltViewModel(),
    permissionsViewModel: PermissionsSettingsViewModel = hiltViewModel()
) {
    val uiState by viewModel.uiState.collectAsStateWithLifecycle()
    // S3226: an edition that declares no sensitive permission has nothing to show on that screen, so
    // the entry goes with its content rather than opening an empty list (same rule as S3178).
    val permissionRows by permissionsViewModel.rows.collectAsStateWithLifecycle()
    WearScreenScaffold(
        contentPadding = PaddingValues(0.dp),
        scrollState = listState,
        positionIndicator = { PositionIndicator(listState) }
    ) {
        BoxWithConstraints(modifier = Modifier.fillMaxSize()) {
            val columns = GridColumnFit.columnsFor(uiState.viewMode, wearListRowWidth(maxWidth).value.toInt())
            val destinations = viewModel.destinationsFor(permissionRows.isNotEmpty())
            WearListColumn(
                modifier = Modifier.fillMaxSize(),
                state = listState,
                verticalArrangement = Arrangement.spacedBy(GRID_GAP)
            ) {
                item {
                    WearFitText(
                        text = stringResource(R.string.settings),
                        style = MaterialTheme.typography.title2,
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(bottom = 8.dp),
                        textAlign = TextAlign.Center
                    )
                }
                settingsItems(
                    destinations = destinations,
                    columns = columns,
                    onClick = navController::navigate
                )
            }
        }
    }
}

private fun ScalingLazyListScope.settingsItems(
    destinations: List<String>,
    columns: Int,
    onClick: (String) -> Unit
) {
    if (columns == SINGLE_COLUMN) {
        items(destinations) { route ->
            val chipPadding = if (wearIsCompactScreen()) COMPACT_CHIP_PADDING else ChipDefaults.ContentPadding
            Chip(
                onClick = { onClick(route) },
                label = {
                    CompositionLocalProvider(LocalTextStyle provides MaterialTheme.typography.caption1) {
                        WearCaptionText(
                            text = stringResource(labelResFor(route)),
                            maxLines = MENU_LABEL_MAX_LINES,
                            textAlign = TextAlign.Center,
                            modifier = Modifier.fillMaxWidth()
                        )
                    }
                },
                contentPadding = chipPadding,
                modifier = Modifier.fillMaxWidth()
            )
        }
        return
    }

    items(destinations.chunked(columns)) { rowDestinations ->
        CenteredGridRow(
            columns = columns,
            itemCount = rowDestinations.size,
            gap = GRID_GAP
        ) {
            rowDestinations.forEach { route ->
                val label = stringResource(labelResFor(route))
                Column(
                    modifier = Modifier
                        .weight(1f)
                        .semantics { contentDescription = label },
                    horizontalAlignment = Alignment.CenterHorizontally
                ) {
                    Column(
                        modifier = Modifier
                            .size(CELL_BUTTON_SIZE)
                            .clickable {
                                onClick(route)
                            },
                        horizontalAlignment = Alignment.CenterHorizontally,
                        verticalArrangement = Arrangement.Center
                    ) {
                        SettingsDestinationIcon(
                            route = route,
                            modifier = Modifier.size(CELL_ICON_SIZE)
                        )
                    }
                    CompositionLocalProvider(LocalTextStyle provides MaterialTheme.typography.caption2) {
                        WearCaptionText(
                            text = label,
                            maxLines = MENU_LABEL_MAX_LINES,
                            textAlign = TextAlign.Center,
                            modifier = Modifier.fillMaxWidth()
                        )
                    }
                }
            }
        }
    }
}

private fun labelResFor(route: String): Int = when (route) {
    SettingsRoutes.SCREEN -> R.string.screen_settings_title
    SettingsRoutes.OTHER -> R.string.settings_group_other
    SettingsRoutes.PERMISSIONS -> R.string.wear_settings_permissions_title
    SettingsRoutes.ABOUT -> R.string.wear_about_title
    else -> R.string.settings
}

@Composable
private fun SettingsDestinationIcon(route: String, modifier: Modifier = Modifier) {
    Icon(
        imageVector = iconFor(route),
        contentDescription = null,
        modifier = modifier
    )
}

private fun iconFor(route: String) = when (route) {
    SettingsRoutes.SCREEN -> Icons.Filled.Settings
    SettingsRoutes.OTHER -> Icons.Filled.MoreHoriz
    SettingsRoutes.PERMISSIONS -> Icons.Filled.Security
    SettingsRoutes.ABOUT -> Icons.Filled.Info
    else -> Icons.Filled.Settings
}

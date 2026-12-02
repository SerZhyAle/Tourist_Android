package com.sza.tourist.wear.ui.home

import androidx.annotation.StringRes
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Settings
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.unit.dp
import androidx.wear.compose.material.ButtonDefaults
import androidx.wear.compose.material.Icon
import com.sza.tourist.wear.R
import com.sza.tourist.wear.ui.common.RectangularButton

private val BAR_VERTICAL_PADDING = 8.dp
private val COMMAND_BUTTON_SIZE = 48.dp
private val COMMAND_ICON_SIZE = 24.dp
private val COMMAND_GAP = 8.dp

/**
 * Screen-wide commands of the program list, drawn under the section content.
 *
 * S1975 / S2472: carries the Settings button centered below the list while the left/right rim
 * controls handle closing/minimizing.
 */
@Composable
fun HomeCommandBar(
    onSettingsClick: () -> Unit
) {
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .padding(vertical = BAR_VERTICAL_PADDING),
        horizontalArrangement = Arrangement.spacedBy(COMMAND_GAP, Alignment.CenterHorizontally)
    ) {
        CommandButton(
            icon = Icons.Filled.Settings,
            labelRes = R.string.settings,
            onClick = onSettingsClick
        )
    }
}

/**
 * One command of the bar. Extracted so size, colours and the label-as-description rule are stated
 * once.
 */
@Composable
private fun CommandButton(
    icon: ImageVector,
    @StringRes labelRes: Int,
    onClick: () -> Unit,
    modifier: Modifier = Modifier
) {
    RectangularButton(
        onClick = onClick,
        modifier = modifier.size(COMMAND_BUTTON_SIZE),
        colors = ButtonDefaults.secondaryButtonColors()
    ) {
        Icon(
            imageVector = icon,
            contentDescription = stringResource(labelRes),
            modifier = Modifier.size(COMMAND_ICON_SIZE)
        )
    }
}

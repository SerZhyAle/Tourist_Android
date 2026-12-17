package com.sza.tourist.wear.ui.common

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.selection.toggleable
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.paint
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import androidx.wear.compose.material.Icon
import androidx.wear.compose.material.LocalContentAlpha
import androidx.wear.compose.material.LocalContentColor
import androidx.wear.compose.material.LocalTextStyle
import androidx.wear.compose.material.MaterialTheme
import androidx.wear.compose.material.ToggleChip
import androidx.wear.compose.material.ToggleChipDefaults
import com.sza.tourist.wear.ui.theme.WearAppTheme

// Wear Material keeps its own toggle metrics internal, so the standard toggle row restates the
// control size once here instead of letting every screen size its own glyph (S3260).
private val TOGGLE_ROW_MIN_HEIGHT = 52.dp
private val TOGGLE_ICON_SIZE = 24.dp
private const val NARROW_MAX_LINES = 2

// BOOLEAN-OPTION 2.1 section 2: the checkbox leads the row with an 8 dp gap to its caption.
private val CHECKBOX_CAPTION_GAP = 8.dp

private val CHECKBOX_ROW_PADDING = PaddingValues(start = 14.dp, top = 6.dp, end = 12.dp, bottom = 6.dp)
private val COMPACT_CHECKBOX_ROW_PADDING = PaddingValues(start = 12.dp, top = 6.dp, end = 10.dp, bottom = 6.dp)
private val COMPACT_RADIO_ROW_PADDING = PaddingValues(start = 8.dp, top = 6.dp, end = 8.dp, bottom = 6.dp)

/**
 * The standard Wear toggle row: one label and a checkbox or radio glyph, drawn with the geometry and
 * typography fixed by `docs/ui/WEAR_UI_COMPONENT_PATTERNS.md` section 2.1.
 *
 * A boolean row (`radio = false`) follows the `BOOLEAN-OPTION` checkbox pattern: the square checkbox
 * sits at reading start with an 8 dp gap, top-aligned with the caption's first line, and the row is
 * exposed as one checkbox. Drawing the pill directly with [ToggleChipDefaults.toggleChipColors] and
 * [MaterialTheme.shapes.large] avoids the empty 24 dp trailing slot + 6 dp spacer that library
 * [ToggleChip] reserves even when `toggleControl` is empty (which squeezed 192 dp rows down to 56 dp
 * of text width). A radio row keeps the library [ToggleChip] with its trailing radio glyph.
 *
 * Both variants render the label via [WearCaptionText] so words that would break mid-word at 16 sp
 * step down to the 12 sp WO-V14 floor instead of tearing across lines.
 *
 * No `secondaryLabel` or `enabled` slot: detekt refuses the eighth parameter and no settings row in
 * the module asks for either, so both stay at the library default until one does.
 */
@Composable
fun StandardWearToggleChip(
    label: String,
    checked: Boolean,
    onCheckedChange: (Boolean) -> Unit,
    modifier: Modifier = Modifier,
    radio: Boolean = false,
    accessibilityLabel: String = label,
    narrow: Boolean = false
) {
    val glyph = if (radio) {
        ToggleChipDefaults.radioIcon(checked)
    } else {
        ToggleChipDefaults.checkboxIcon(checked)
    }
    val tint = if (checked) {
        WearAppTheme.colors.toggleOn
    } else {
        WearAppTheme.colors.toggleOff
    }
    val isCompact = wearIsCompactScreen()
    val labelMaxLines = if (narrow) NARROW_MAX_LINES else Int.MAX_VALUE
    val colors = ToggleChipDefaults.toggleChipColors()

    if (!radio) {
        val background = colors.background(enabled = true, checked = checked).value
        val contentColor = colors.contentColor(enabled = true, checked = checked).value
        val described = if (accessibilityLabel != label) {
            modifier.semantics { contentDescription = accessibilityLabel }
        } else {
            modifier
        }
        Box(
            contentAlignment = Alignment.CenterStart,
            modifier = described
                .fillMaxWidth()
                .heightIn(min = TOGGLE_ROW_MIN_HEIGHT)
                .clip(MaterialTheme.shapes.large)
                .paint(painter = background, contentScale = ContentScale.Crop)
                .toggleable(
                    value = checked,
                    role = Role.Checkbox,
                    onValueChange = onCheckedChange
                )
                .padding(if (isCompact) COMPACT_CHECKBOX_ROW_PADDING else CHECKBOX_ROW_PADDING)
        ) {
            Row(modifier = Modifier.fillMaxWidth()) {
                StateGlyph(glyph, tint, Modifier.align(Alignment.Top))
                Spacer(Modifier.width(CHECKBOX_CAPTION_GAP))
                CompositionLocalProvider(
                    LocalContentColor provides contentColor,
                    LocalContentAlpha provides contentColor.alpha,
                    LocalTextStyle provides MaterialTheme.typography.caption1
                ) {
                    WearCaptionText(
                        text = label,
                        maxLines = labelMaxLines,
                        modifier = Modifier
                            .weight(1f)
                            .align(Alignment.CenterVertically),
                        hyphenateAtFloor = true
                    )
                }
            }
        }
        return
    }

    val described = if (accessibilityLabel != label) {
        modifier.semantics { contentDescription = accessibilityLabel }
    } else {
        modifier
    }

    ToggleChip(
        checked = checked,
        onCheckedChange = { value ->
            onCheckedChange(value)
        },
        modifier = described
            .fillMaxWidth()
            .heightIn(min = TOGGLE_ROW_MIN_HEIGHT),
        label = {
            CompositionLocalProvider(LocalTextStyle provides MaterialTheme.typography.caption1) {
                WearCaptionText(
                    text = label,
                    maxLines = labelMaxLines,
                    hyphenateAtFloor = true
                )
            }
        },
        toggleControl = {
            StateGlyph(glyph, tint)
        },
        colors = colors,
        contentPadding = if (isCompact) COMPACT_RADIO_ROW_PADDING else ToggleChipDefaults.ContentPadding
    )
}

@Composable
private fun StateGlyph(glyph: ImageVector, tint: Color, modifier: Modifier = Modifier) {
    Icon(
        imageVector = glyph,
        contentDescription = null,
        tint = tint,
        modifier = modifier.size(TOGGLE_ICON_SIZE)
    )
}

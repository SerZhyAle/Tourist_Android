package com.sza.tourist.wear.tile

import android.content.Context
import androidx.core.content.ContextCompat
import androidx.wear.protolayout.ActionBuilders
import androidx.wear.protolayout.ColorBuilders
import androidx.wear.protolayout.DeviceParametersBuilders
import androidx.wear.protolayout.DimensionBuilders
import androidx.wear.protolayout.LayoutElementBuilders
import androidx.wear.protolayout.ModifiersBuilders
import androidx.wear.protolayout.material.Button
import androidx.wear.protolayout.material.ButtonColors
import androidx.wear.protolayout.material.ButtonDefaults
import androidx.wear.protolayout.material.Colors
import androidx.wear.protolayout.material.CompactChip
import androidx.wear.protolayout.material.Text
import androidx.wear.protolayout.material.Typography
import androidx.wear.protolayout.material.layouts.MultiButtonLayout
import androidx.wear.protolayout.material.layouts.PrimaryLayout
import com.sza.tourist.wear.MainActivity
import com.sza.tourist.wear.R
import com.sza.tourist.wear.domain.model.WearLaunchExtra
import com.sza.tourist.wear.domain.model.WearLaunchTarget
import com.sza.tourist.wear.domain.model.WearTileContent
import com.sza.tourist.wear.domain.model.WearTileRunningProgram
import com.sza.tourist.wear.domain.model.WearTileShortcut
import com.sza.tourist.wear.domain.model.extras
import dagger.hilt.android.qualifiers.ApplicationContext
import timber.log.Timber
import javax.inject.Inject

/**
 * S1955 / S2511 / S3434 / S3555: Builds ProtoLayout element trees for Wear OS tiles based on [WearTileContent].
 *
 * Every layout decision comes from `WearTileLayoutPlan`; what is left here is the drawing.
 */
class WearTileLayoutBuilder @Inject constructor(
    @ApplicationContext private val context: Context
) {

    fun build(
        content: WearTileContent,
        deviceParameters: DeviceParametersBuilders.DeviceParameters
    ): LayoutElementBuilders.Layout {
        val rootElement = when (content) {
            is WearTileContent.Shortcuts -> buildShortcutsLayout(content, deviceParameters)
        }

        return LayoutElementBuilders.Layout.Builder()
            .setRoot(rootElement)
            .build()
    }

    /**
     * S2511: a grid of icon buttons, one per shortcut, cut to what the grid holds by `planShortcutGrid`.
     *
     * S3555: while a program runs, the grid shares a `PrimaryLayout` with a label saying what runs and a
     * chip that opens it (WO-V4).
     */
    private fun buildShortcutsLayout(
        content: WearTileContent.Shortcuts,
        deviceParameters: DeviceParametersBuilders.DeviceParameters
    ): LayoutElementBuilders.LayoutElement {
        val plan = planShortcutGrid(
            content.entries,
            overflow = overflowShortcut(context),
            capacity = shortcutGridCapacity(content)
        )
        if (plan.dropped > 0) {
            Timber.w(
                "Shortcut tile holds %d entries, %d cells - the last %d are behind the overflow cell",
                content.entries.size,
                plan.shown.size,
                plan.dropped
            )
        }

        val grid = buildShortcutGrid(plan.shown)
        val running = content.running
        return if (running == null) {
            LayoutElementBuilders.Box.Builder()
                .addContent(grid)
                .setHeight(DimensionBuilders.expand())
                .setWidth(DimensionBuilders.expand())
                .build()
        } else {
            buildRunningLayout(grid, running, deviceParameters)
        }
    }

    private fun buildRunningLayout(
        grid: LayoutElementBuilders.LayoutElement,
        running: WearTileRunningProgram,
        deviceParameters: DeviceParametersBuilders.DeviceParameters
    ): LayoutElementBuilders.LayoutElement {
        val clickable = ModifiersBuilders.Clickable.Builder()
            .setOnClick(buildLaunchAction(WearLaunchTarget.Destination(running.destinationId)))
            .setId(RUNNING_CLICK_ID)
            .build()

        val label = Text.Builder(context, running.label)
            .setTypography(Typography.TYPOGRAPHY_CAPTION1)
            .setColor(ColorBuilders.argb(Colors.DEFAULT.primary))
            .setMaxLines(2)
            .build()
        val chip = CompactChip.Builder(
            context,
            context.getString(R.string.wear_tile_programs_running_open),
            clickable,
            deviceParameters
        )
            .setContentDescription(running.contentDescription)
            .build()
        return PrimaryLayout.Builder(deviceParameters)
            .setResponsiveContentInsetEnabled(true)
            .setPrimaryLabelTextContent(label)
            .setContent(grid)
            .setPrimaryChipContent(chip)
            .build()
    }

    private fun buildShortcutGrid(cells: List<WearTileShortcut>): LayoutElementBuilders.LayoutElement {
        val layoutBuilder = MultiButtonLayout.Builder()
        cells.forEach { shortcut ->
            val clickable = ModifiersBuilders.Clickable.Builder()
                .setOnClick(buildLaunchAction(shortcut.launchTarget))
                .setId(shortcut.launchTarget.clickId())
                .build()
            // S3434: the decorated look - the glyph on a plate in its entity's hue, sized by the plate.
            val plate = ContextCompat.getColor(context, tilePlateHueFor(shortcut.destinationId))
            layoutBuilder.addButtonContent(
                Button.Builder(context, clickable)
                    .setButtonColors(ButtonColors(plate, onPlateColorFor(plate)))
                    .setIconContent(
                        tileImageResourceId(tileShortcutIconFor(shortcut.destinationId)),
                        DimensionBuilders.dp(ButtonDefaults.DEFAULT_SIZE.value * TILE_PLATE_GLYPH_RATIO)
                    )
                    .setContentDescription(shortcut.contentDescription)
                    .build()
            )
        }
        return layoutBuilder.build()
    }

    /**
     * S2511: every extra crosses with its declared type via [WearLaunchTarget.extras].
     */
    private fun buildLaunchAction(target: WearLaunchTarget): ActionBuilders.LaunchAction {
        val activityBuilder = ActionBuilders.AndroidActivity.Builder()
            .setPackageName(context.packageName)
            .setClassName(MainActivity::class.java.name)

        val extras = target.extras()
        extras.forEach { (key, extra) ->
            val value = when (extra) {
                is WearLaunchExtra.Text -> ActionBuilders.stringExtra(extra.value)
                is WearLaunchExtra.Number -> ActionBuilders.intExtra(extra.value)
            }
            activityBuilder.addKeyToExtraMapping(key, value)
        }

        return ActionBuilders.LaunchAction.Builder()
            .setAndroidActivity(activityBuilder.build())
            .build()
    }

    private companion object {
        const val RUNNING_CLICK_ID = "open_running"
    }
}

package com.sza.tourist.wear.tile

import androidx.annotation.ColorInt
import androidx.annotation.ColorRes
import androidx.annotation.DrawableRes
import com.sza.tourist.wear.R
import com.sza.tourist.wear.domain.model.WearDestinationId
import com.sza.tourist.wear.domain.model.appIdFor
import com.sza.tourist.wear.ui.apps.WearAppAccentCatalog
import com.sza.tourist.wear.ui.apps.WearAppIconCatalog
import kotlin.math.pow

/**
 * S2751: the glyph a tile cell wears, chosen where the tile is drawn rather than where it is composed.
 *
 * Every arm delegates to the table the matching screen already draws from - never a drawable literal.
 * One entity wears one glyph on every entrance, and the overflow cell stands for no entity (S2511).
 */
@DrawableRes
internal fun tileShortcutIconFor(destination: WearDestinationId): Int {
    val program = appIdFor(destination)
    if (program != null) {
        return WearAppIconCatalog.iconFor(program)
    }
    return when (destination) {
        WearDestinationId.BATTERY_STATUS -> R.drawable.ic_complication_battery
        else -> R.drawable.ic_open_in_new
    }
}

/**
 * S3434: the hue of the plate a tile cell draws its glyph on - ICON-RENDER 0.10 section 10 puts a watch
 * tile on the decorated look, and the hue is the one the same entity already wears on the watch's own
 * screens, so a cell and its row read as one thing.
 *
 * A program answers with its Apps-list accent. The overflow cell stands for no entity and takes the
 * neutral `OTHER` tone.
 */
@ColorRes
internal fun tilePlateHueFor(destination: WearDestinationId): Int {
    val program = appIdFor(destination)
    return if (program != null) {
        WearAppAccentCatalog.accentFor(program)
    } else {
        R.color.color_media_other
    }
}

/**
 * The glyph colour on a plate, per ICON-RENDER 0.10 item D: white wherever white reaches 3:1 against the
 * plate, dark otherwise - so the amber plate, too light for white, still carries a legible glyph.
 */
@ColorInt
internal fun onPlateColorFor(@ColorInt plateArgb: Int): Int {
    val contrastWithWhite = (WHITE_LUMINANCE + LUMINANCE_FLARE) / (relativeLuminance(plateArgb) + LUMINANCE_FLARE)
    return if (contrastWithWhite >= MIN_ON_PLATE_CONTRAST) ON_PLATE_LIGHT else ON_PLATE_DARK
}

/** ICON-RENDER 0.10 item E: the glyph's 24 grid spans this share of the visible plate side. */
internal const val TILE_PLATE_GLYPH_RATIO = 0.6f

private fun relativeLuminance(@ColorInt argb: Int): Double {
    val red = linearChannel((argb shr RED_SHIFT) and CHANNEL_MASK)
    val green = linearChannel((argb shr GREEN_SHIFT) and CHANNEL_MASK)
    val blue = linearChannel(argb and CHANNEL_MASK)
    return RED_WEIGHT * red + GREEN_WEIGHT * green + BLUE_WEIGHT * blue
}

private fun linearChannel(channel: Int): Double {
    val srgb = channel / CHANNEL_MAX
    return if (srgb <= SRGB_LINEAR_KNEE) {
        srgb / SRGB_LINEAR_SLOPE
    } else {
        ((srgb + SRGB_OFFSET) / (1 + SRGB_OFFSET)).pow(SRGB_GAMMA)
    }
}

private const val MIN_ON_PLATE_CONTRAST = 3.0
private const val ON_PLATE_LIGHT = 0xFFFFFFFF.toInt()
private const val ON_PLATE_DARK = 0xFF1F1F1F.toInt()
private const val WHITE_LUMINANCE = 1.0
private const val LUMINANCE_FLARE = 0.05
private const val RED_SHIFT = 16
private const val GREEN_SHIFT = 8
private const val CHANNEL_MASK = 0xFF
private const val CHANNEL_MAX = 255.0
private const val SRGB_LINEAR_KNEE = 0.03928
private const val SRGB_LINEAR_SLOPE = 12.92
private const val SRGB_OFFSET = 0.055
private const val SRGB_GAMMA = 2.4
private const val RED_WEIGHT = 0.2126
private const val GREEN_WEIGHT = 0.7152
private const val BLUE_WEIGHT = 0.0722

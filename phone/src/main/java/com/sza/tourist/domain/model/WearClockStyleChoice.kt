package com.sza.tourist.domain.model

/**
 * S4562: the clock typefaces the watch face and the watch app can draw, in the watch's own order.
 *
 * [wireName] is the whole contract with the watch's `WearClockTypeface` - the face decodes the ordinal of
 * that enum, so the set and its order are frozen here too: append, never reorder. A name the watch does not
 * know reads there as [DEFAULT]. The set is declared once in FastMediaSorter's `scripts/fonts/build-clock-fonts.py`.
 */
enum class WearClockTypeface(val wireName: String) {
    DEFAULT("default"),
    CONDENSED("condensed"),
    SERIF("serif"),
    MONOSPACE("monospace"),
    CASUAL("casual"),
    BEBAS("bebas"),
    AUDIOWIDE("audiowide"),
    LOBSTER("lobster"),
    PACIFICO("pacifico"),
    ABRIL("abril"),
    RIGHTEOUS("righteous"),
    PIXEL("pixel"),
    SHARETECH("sharetech"),
    STENCIL("stencil"),
    MONOTON("monoton"),
    BUNGEE("bungee"),
    TERMINAL("terminal"),
    BLACKLETTER("blackletter"),
    BANGERS("bangers"),
    RUBIKMONO("rubikmono");

    companion object {
        fun fromWireNameOrDefault(name: String?): WearClockTypeface =
            entries.firstOrNull { it.wireName == name } ?: DEFAULT
    }
}

/**
 * WAVE-PARTICLES section 3.3 palette keys, in the watch's order. The member name is the wire value; the
 * watch face packs the ordinal, so the order is frozen.
 */
enum class WearClockPalette {
    DYNAMIC,
    GREEN,
    PINK,
    BLUE;

    companion object {
        fun fromNameOrDefault(name: String?): WearClockPalette =
            entries.firstOrNull { it.name == name } ?: DYNAMIC
    }
}

/**
 * TOURST-0133: what the Settings clock-style picker holds - the three choices a FastMediaSorter phone takes from
 * its launcher's clock gadget and wallpaper, which this product has not. They style the watch face's time, the
 * seconds and the waves, and repeat on the watch app's backdrop.
 */
data class WearClockStyleChoice(
    val typeface: WearClockTypeface = WearClockTypeface.DEFAULT,
    val secondsVisible: Boolean = false,
    val palette: WearClockPalette = WearClockPalette.DYNAMIC,
) {
    companion object {
        val DEFAULT = WearClockStyleChoice()
    }
}

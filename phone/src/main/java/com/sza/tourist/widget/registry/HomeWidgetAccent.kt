package com.sza.tourist.widget.registry

import android.content.Context
import android.widget.RemoteViews
import androidx.annotation.ColorRes
import androidx.annotation.IdRes
import androidx.core.content.ContextCompat
import com.sza.tourist.R

/**
 * S2889 (ported in TOURST-0134): the one place a home widget's identity glyph becomes a colour.
 */
object HomeWidgetAccent {

    /**
     * Widgets whose glyph colour states something other than which program it is.
     */
    private val STATE_CARRYING_WIDGETS = setOf(
        // The home-screen cell is a chronometer plus a transport button - it shows no identity glyph at all.
        "stopwatch",
    )

    private val accents: Map<String, Int> = mapOf(
        "tourist_info" to R.color.color_program_accent_green,
        "front_flashlight" to R.color.color_program_accent_amber,
        "water_flashlight" to R.color.color_program_accent_amber,
    )

    /** The tone of the sub-program this widget stands for, or null when it has none or must keep its own. */
    @ColorRes
    fun accentResFor(widgetKey: String): Int? {
        if (widgetKey in STATE_CARRYING_WIDGETS) return null
        return accents[widgetKey]
    }

    /** Widget keys this object refuses to colour, exposed so a test can pin the set rather than trust it. */
    val stateCarryingWidgets: Set<String> get() = STATE_CARRYING_WIDGETS

    /**
     * Paints [viewId] with the widget's tone, or leaves it alone when the widget has none.
     */
    fun applyIconTint(views: RemoteViews, @IdRes viewId: Int, context: Context, widgetKey: String) {
        val accentRes = accentResFor(widgetKey) ?: return
        views.setInt(viewId, "setColorFilter", ContextCompat.getColor(context, accentRes))
    }
}

package com.sza.tourist.wear.complication

import android.provider.AlarmClock
import androidx.annotation.DrawableRes
import androidx.annotation.StringRes
import com.sza.tourist.wear.R
import com.sza.tourist.wear.domain.capability.WearRestrictedCapabilities
import com.sza.tourist.wear.domain.catalog.WearAppCatalog
import com.sza.tourist.wear.domain.model.WearDestinationId
import com.sza.tourist.wear.domain.model.WearFaceSlotOption
import com.sza.tourist.wear.domain.model.WearFaceSystemItem
import com.sza.tourist.wear.domain.model.WearHikingReading
import com.sza.tourist.wear.domain.model.destinationFor
import com.sza.tourist.wear.tile.tileShortcutIconFor

/** S3558: what a face slot draws, decided before anything is read from the device. */
sealed interface WearFaceSlotPlan {

    /** Draws nothing - the `none` choice. */
    data object Blank : WearFaceSlotPlan

    /** A glyph and no value; the tap opens [destination] inside this app. */
    data class Shortcut(@DrawableRes val icon: Int, val destination: WearDestinationId) : WearFaceSlotPlan

    /**
     * A system value or screen. [tapAction] is an implicit activity action, or null for no tap;
     * [needsHandler] means the slot has nothing to offer at all when no activity answers that action.
     */
    data class System(
        @DrawableRes val icon: Int,
        val item: WearFaceSystemItem,
        val tapAction: String?,
        val needsHandler: Boolean
    ) : WearFaceSlotPlan

    /** S4944: a glyph-only button whose tap raises the watch app's dark screen-off overlay. */
    data class ScreenOff(@DrawableRes val icon: Int = R.drawable.ic_night_mode) : WearFaceSlotPlan

    /** S5265: dual-percentage watch/phone battery slot whose tap opens the battery status screen. */
    data class Battery(@DrawableRes val icon: Int = R.drawable.ic_complication_battery) : WearFaceSlotPlan

    /** S5266: day/month date text with no glyph; the tap opens the watch's calendar when one answers. */
    data object Date : WearFaceSlotPlan

    /** FMSAND-5669 / TOURST-0190: a passive hiking reading; the tap opens Tourist on that reading. */
    data class Hiking(val reading: WearHikingReading) : WearFaceSlotPlan
}

/**
 * S3558: maps a slot choice to a [WearFaceSlotPlan]. Pure - the Android reads (battery, alarm, the
 * activity resolve) happen in the service, so the whole id-to-content table is unit-testable.
 */
object WearFaceSlotContentResolver {

    fun planFor(option: WearFaceSlotOption): WearFaceSlotPlan = when (option) {
        WearFaceSlotOption.None -> WearFaceSlotPlan.Blank
        is WearFaceSlotOption.Destination -> WearFaceSlotPlan.Shortcut(tileShortcutIconFor(option.id), option.id)
        is WearFaceSlotOption.System -> systemPlanFor(option.item)
        is WearFaceSlotOption.Hiking -> WearFaceSlotPlan.Hiking(option.reading)
    }

    // NEXT_ALARM keeps its value when no alarm screen answers - only the tap goes, while the two
    // screen-only items have nothing left to draw without one.
    private fun systemPlanFor(item: WearFaceSystemItem): WearFaceSlotPlan = when (item) {
        WearFaceSystemItem.BATTERY -> WearFaceSlotPlan.Battery(R.drawable.ic_complication_battery)
        WearFaceSystemItem.DATE -> WearFaceSlotPlan.Date
        WearFaceSystemItem.NEXT_ALARM -> WearFaceSlotPlan.System(
            R.drawable.ic_complication_alarm,
            item,
            tapAction = AlarmClock.ACTION_SHOW_ALARMS,
            needsHandler = false
        )
        WearFaceSystemItem.ALARMS -> WearFaceSlotPlan.System(
            R.drawable.ic_complication_alarm,
            item,
            tapAction = AlarmClock.ACTION_SHOW_ALARMS,
            needsHandler = true
        )
        WearFaceSystemItem.TIMER -> WearFaceSlotPlan.System(
            R.drawable.ic_complication_timer,
            item,
            tapAction = AlarmClock.ACTION_SHOW_TIMERS,
            needsHandler = true
        )
        WearFaceSystemItem.SCREEN_OFF -> WearFaceSlotPlan.ScreenOff(R.drawable.ic_night_mode)
    }

    /**
     * The name a destination is read aloud by, taken from the catalog the Apps list draws, so a slot never
     * carries a caption of its own. Null for [WearDestinationId.HOME] and for a program this edition
     * withholds - the caller falls back to the app's name.
     */
    @StringRes
    fun labelResFor(destination: WearDestinationId, capabilities: WearRestrictedCapabilities): Int? =
        WearAppCatalog.apps(capabilities).firstOrNull { destinationFor(it.id) == destination }?.labelRes
}

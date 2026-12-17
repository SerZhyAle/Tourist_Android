package com.sza.tourist.wear.complication

import android.provider.AlarmClock
import com.sza.tourist.wear.R
import com.sza.tourist.wear.domain.model.WearDestinationId
import com.sza.tourist.wear.domain.model.WearFaceSlotOption
import com.sza.tourist.wear.domain.model.WearFaceSystemItem
import com.sza.tourist.wear.domain.model.WearHikingReading
import com.sza.tourist.wear.tile.tileShortcutIconFor
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class WearFaceSlotContentResolverTest {

    private fun plan(wireId: String): WearFaceSlotPlan =
        WearFaceSlotContentResolver.planFor(requireNotNull(WearFaceSlotOption.fromWireId(wireId)))

    @Test
    fun `every destination id parses and becomes a shortcut wearing its tile glyph`() {
        WearDestinationId.entries.forEach { id ->
            assertEquals(
                WearFaceSlotPlan.Shortcut(tileShortcutIconFor(id), id),
                plan("dest:${id.name}")
            )
        }
    }

    @Test
    fun `system ids map to their value, tap action and handler need`() {
        assertEquals(
            WearFaceSlotPlan.Battery(R.drawable.ic_complication_battery),
            plan("sys:BATTERY")
        )
        assertEquals(WearFaceSlotPlan.Date, plan("sys:DATE"))
        assertEquals(
            WearFaceSlotPlan.System(
                R.drawable.ic_complication_alarm,
                WearFaceSystemItem.NEXT_ALARM,
                AlarmClock.ACTION_SHOW_ALARMS,
                false
            ),
            plan("sys:NEXT_ALARM")
        )
        assertEquals(
            WearFaceSlotPlan.System(
                R.drawable.ic_complication_alarm,
                WearFaceSystemItem.ALARMS,
                AlarmClock.ACTION_SHOW_ALARMS,
                true
            ),
            plan("sys:ALARMS")
        )
        assertEquals(
            WearFaceSlotPlan.System(
                R.drawable.ic_complication_timer,
                WearFaceSystemItem.TIMER,
                AlarmClock.ACTION_SHOW_TIMERS,
                true
            ),
            plan("sys:TIMER")
        )
        assertEquals(
            WearFaceSlotPlan.ScreenOff(R.drawable.ic_night_mode),
            plan("sys:SCREEN_OFF")
        )
    }

    @Test
    fun `hiking readings map to hiking plans`() {
        WearHikingReading.entries.forEach { reading ->
            assertEquals(WearFaceSlotPlan.Hiking(reading), plan("hike:${reading.name}"))
        }
    }

    @Test
    fun `none draws nothing`() {
        assertEquals(WearFaceSlotPlan.Blank, plan("none"))
    }

    @Test
    fun `every advertised option has a resolver branch`() {
        // An option the phone can send must never reach the face as an unplanned value: each of the three
        // families of the wire has a plan, and the exhaustive when of planFor would not compile otherwise.
        val options = WearDestinationId.entries.map { WearFaceSlotOption.Destination(it) } +
            WearFaceSystemItem.entries.map { WearFaceSlotOption.System(it) } +
            WearHikingReading.entries.map { WearFaceSlotOption.Hiking(it) } +
            WearFaceSlotOption.None
        options.forEach { option -> WearFaceSlotContentResolver.planFor(option) }
    }

    @Test
    fun `wire ids round-trip and unknown ones parse to null`() {
        val options = WearDestinationId.entries.map { WearFaceSlotOption.Destination(it) } +
            WearFaceSystemItem.entries.map { WearFaceSlotOption.System(it) } +
            WearHikingReading.entries.map { WearFaceSlotOption.Hiking(it) } +
            WearFaceSlotOption.None
        options.forEach { option -> assertEquals(option, WearFaceSlotOption.fromWireId(option.wireId)) }

        // data: ids are FastMediaSorter's app-content choices, which this wire does not carry.
        listOf("dest:", "dest:tourist", "sys:WEATHER", "hike:UNKNOWN", "data:FAVOURITES_COUNT", "NONE", "", null).forEach { id ->
            assertNull(id, WearFaceSlotOption.fromWireId(id))
        }
    }
}

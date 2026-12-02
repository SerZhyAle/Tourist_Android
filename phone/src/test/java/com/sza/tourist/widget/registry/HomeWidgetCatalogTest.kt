package com.sza.tourist.widget.registry

import com.sza.tourist.R
import com.sza.tourist.widget.FrontFlashlightWidgetProvider
import com.sza.tourist.widget.StopwatchWidgetProvider
import com.sza.tourist.widget.TouristInfoWidgetProvider
import com.sza.tourist.widget.WaterFlashlightWidgetProvider
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class HomeWidgetCatalogTest {

    @Test
    fun `catalog lists all four kit widgets in FastMediaSorter registry order`() {
        val entries = HomeWidgetCatalog.allEntries
        assertEquals(
            listOf(
                TouristInfoWidgetProvider::class.java,
                FrontFlashlightWidgetProvider::class.java,
                WaterFlashlightWidgetProvider::class.java,
                StopwatchWidgetProvider::class.java,
            ),
            entries.map { it.providerClass },
        )
        assertEquals(
            listOf("tourist_info", "front_flashlight", "water_flashlight", "stopwatch"),
            entries.map { it.gadgetKey },
        )
    }

    @Test
    fun `widget accents match FastMediaSorter palette and leave state-carrying stopwatch untinted`() {
        assertEquals(R.color.color_program_accent_green, HomeWidgetAccent.accentResFor("tourist_info"))
        assertEquals(R.color.color_program_accent_amber, HomeWidgetAccent.accentResFor("front_flashlight"))
        assertEquals(R.color.color_program_accent_amber, HomeWidgetAccent.accentResFor("water_flashlight"))
        assertNull(HomeWidgetAccent.accentResFor("stopwatch"))
    }
}

package com.sza.tourist.core

import com.sza.tourist.R
import org.junit.Assert.assertEquals
import org.junit.Test

class AppShortcutsManagerTest {

    @Test
    fun `dynamic slots are the platform limit minus the declared static shortcuts`() {
        assertEquals(13, DynamicShortcutBudget.dynamicSlots(platformMax = 15, staticCount = 2))
    }

    @Test
    fun `a limit lowered below the static count leaves no dynamic slot instead of a negative one`() {
        assertEquals(0, DynamicShortcutBudget.dynamicSlots(platformMax = 1, staticCount = 2))
    }

    @Test
    fun `journal order wins and fallback only fills the remaining places`() {
        val ranked = DynamicShortcutBudget.rankWithinBudget(
            journal = listOf("route_sos", "route_water_flashlight"),
            fallback = listOf("route_front_flashlight", "route_stopwatch"),
            slots = 3,
        ) { it }

        assertEquals(listOf("route_sos", "route_water_flashlight", "route_front_flashlight"), ranked)
    }

    @Test
    fun `a shortcut present in both sources is published once at its primary rank`() {
        val ranked = DynamicShortcutBudget.rankWithinBudget(
            journal = listOf("route_sos", "route_stopwatch"),
            fallback = listOf("route_sos", "route_counter"),
            slots = 5,
        ) { it }

        assertEquals(listOf("route_sos", "route_stopwatch", "route_counter"), ranked)
    }

    @Test
    fun `nothing beyond the budget is built`() {
        val ranked = DynamicShortcutBudget.rankWithinBudget(
            journal = listOf("a", "b", "c"),
            fallback = listOf("d"),
            slots = 0,
        ) { it }

        assertEquals(emptyList<String>(), ranked)
    }

    @Test
    fun `kit descriptors publish the five programs in order with FastMediaSorter icons and hues`() {
        val descriptors = AppShortcutsManager.kitDescriptors
        assertEquals(
            listOf(
                "route_sos",
                "route_water_flashlight",
                "route_front_flashlight",
                "route_stopwatch",
                "route_counter",
            ),
            descriptors.map { it.id },
        )
        assertEquals(
            listOf(
                R.drawable.ic_sos,
                R.drawable.ic_water_flashlight,
                R.drawable.ic_front_flashlight,
                R.drawable.ic_stopwatch,
                R.drawable.ic_add,
            ),
            descriptors.map { it.iconRes },
        )
        assertEquals(
            listOf(
                R.color.color_program_accent_red,
                R.color.color_program_accent_amber,
                R.color.color_program_accent_amber,
                R.color.color_program_accent_orange,
                R.color.color_program_accent_green,
            ),
            descriptors.map { it.hueRes },
        )
    }
}

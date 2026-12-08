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
    fun `leading entries keep their places ahead of every recent`() {
        val ranked = DynamicShortcutBudget.rankByRecency(
            leading = listOf("route_sos"),
            recents = listOf("route_counter" to 10L, "route_stopwatch" to 30L),
            slots = 3,
        ) { it }

        assertEquals(listOf("route_sos", "route_stopwatch", "route_counter"), ranked)
    }

    @Test
    fun `an object offered by two sources is published once at its latest time`() {
        val ranked = DynamicShortcutBudget.rankByRecency(
            leading = emptyList(),
            recents = listOf("route_stopwatch" to 5L, "route_counter" to 20L, "route_stopwatch" to 40L),
            slots = 5,
        ) { it }

        assertEquals(listOf("route_stopwatch", "route_counter"), ranked)
    }

    @Test
    fun `no kind holds a quota - newer entries of one kind push out an older one of another`() {
        val ranked = DynamicShortcutBudget.rankByRecency(
            leading = emptyList(),
            recents = listOf(
                "resource_1" to 1L,
                "recent_stream_a" to 4L,
                "recent_stream_b" to 3L,
                "recent_stream_c" to 2L,
            ),
            slots = 3,
        ) { it }

        assertEquals(listOf("recent_stream_a", "recent_stream_b", "recent_stream_c"), ranked)
    }

    @Test
    fun `a recent already leading is not published twice`() {
        val ranked = DynamicShortcutBudget.rankByRecency(
            leading = listOf("route_sos"),
            recents = listOf("route_sos" to 99L, "route_counter" to 1L),
            slots = 5,
        ) { it }

        assertEquals(listOf("route_sos", "route_counter"), ranked)
    }

    @Test
    fun `nothing beyond the budget is built`() {
        val ranked = DynamicShortcutBudget.rankByRecency(
            leading = listOf("a"),
            recents = listOf("b" to 1L),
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

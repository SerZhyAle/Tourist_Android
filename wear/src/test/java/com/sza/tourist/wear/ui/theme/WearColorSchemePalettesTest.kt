package com.sza.tourist.wear.ui.theme

import androidx.compose.ui.graphics.Color
import com.sza.tourist.wear.domain.model.WearColorScheme
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * Unit tests for S2522 / TOURST-0139 watch colour scheme model and palettes.
 */
class WearColorSchemePalettesTest {

    @Test
    fun `default scheme is DARK and eight schemes split evenly between dark and light`() {
        assertEquals(WearColorScheme.DARK, WearColorScheme.DEFAULT)
        assertEquals(8, WearColorScheme.entries.size)
        val light = WearColorScheme.entries.filter { it.isLight }
        val dark = WearColorScheme.entries.filterNot { it.isLight }
        assertEquals(
            setOf(
                WearColorScheme.LIGHT,
                WearColorScheme.LIGHT_GREEN,
                WearColorScheme.LIGHT_BLUE,
                WearColorScheme.LIGHT_RED
            ),
            light.toSet()
        )
        assertEquals(
            setOf(
                WearColorScheme.DARK,
                WearColorScheme.DARK_GREEN,
                WearColorScheme.DARK_BLUE,
                WearColorScheme.DARK_RED
            ),
            dark.toSet()
        )
    }

    @Test
    fun `fromNameOrDefault resolves every member and maps AUTO or unknown to DARK`() {
        WearColorScheme.entries.forEach { scheme ->
            assertEquals(scheme, WearColorScheme.fromNameOrDefault(scheme.name))
        }
        assertEquals(WearColorScheme.DARK, WearColorScheme.fromNameOrDefault(null))
        assertEquals(WearColorScheme.DARK, WearColorScheme.fromNameOrDefault(""))
        assertEquals(WearColorScheme.DARK, WearColorScheme.fromNameOrDefault("AUTO"))
        assertEquals(WearColorScheme.DARK, WearColorScheme.fromNameOrDefault("UNKNOWN_SCHEME"))
    }

    @Test
    fun `dark schemes pair dark backgrounds with white content and light schemes pair light backgrounds with near-black content`() {
        val nearBlack = Color(0xFF1B1B1B)
        val darkError = Color(0xFFEF5350)
        val lightError = Color(0xFFD32F2F)

        WearColorScheme.entries.forEach { scheme ->
            val palette = paletteFor(scheme)
            val bgLuminance = 0.299f * palette.background.red +
                0.587f * palette.background.green +
                0.114f * palette.background.blue

            if (scheme.isLight) {
                assertTrue("Expected light background for $scheme, got $bgLuminance", bgLuminance > 0.85f)
                assertEquals(Color.White, palette.surface)
                assertEquals(nearBlack, palette.onBackground)
                assertEquals(nearBlack, palette.onSurface)
                assertEquals(lightError, palette.error)
                assertEquals(Color.White, palette.onError)
            } else {
                assertTrue("Expected dark background for $scheme, got $bgLuminance", bgLuminance < 0.15f)
                assertEquals(Color.White, palette.onBackground)
                assertEquals(Color.White, palette.onSurface)
                assertEquals(darkError, palette.error)
                assertEquals(Color.Black, palette.onError)
            }
        }
    }

    @Test
    fun `every scheme defines a distinct primary accent and DARK preserves default black background`() {
        val primaries = WearColorScheme.entries.map { paletteFor(it).primary }.toSet()
        assertEquals(WearColorScheme.entries.size, primaries.size)

        val dark = paletteFor(WearColorScheme.DARK)
        assertEquals(Color.Black, dark.background)
        assertEquals(Color(0xFFAECBFA), dark.primary)
        assertFalse(WearColorScheme.DARK.isLight)
        assertTrue(WearColorScheme.LIGHT.isLight)
    }
}

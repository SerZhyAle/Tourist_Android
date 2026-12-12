package com.sza.tourist.ui.stopwatch.helpers

import com.sza.tourist.ui.stopwatch.helpers.StopwatchRegionButtonSizer.ContentWidths
import com.sza.tourist.ui.stopwatch.helpers.StopwatchRegionButtonSizer.Tokens
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

/** The size of Start/Lap and Stop/Reset in the regions a phone really shows; one pixel stands for one dp. */
class StopwatchRegionButtonSizerTest {

    private val tokens = Tokens(minWidth = 88, largeWidth = 192, minHeight = 48, largeHeight = 120, gap = 8)
    private val shortLarge = ContentWidths(primary = 118, secondary = 107)
    private val shortBase = ContentWidths(primary = 88, secondary = 77)
    private val germanLarge = ContentWidths(primary = 118, secondary = 204)
    private val germanBase = ContentWidths(primary = 88, secondary = 132)

    private fun resolve(
        panelWidth: Int,
        regionHeight: Int,
        large: ContentWidths = shortLarge,
        base: ContentWidths = shortBase,
    ) = StopwatchRegionButtonSizer.resolve(panelWidth, regionHeight, tokens, large, base)

    @Test
    fun `one participant gets the large target and the large caption`() {
        val sizes = resolve(panelWidth = 395, regionHeight = 622)
        assertEquals(192, sizes.primaryWidth)
        assertEquals(192, sizes.secondaryWidth)
        assertEquals(120, sizes.height)
        assertTrue(sizes.largeText)
    }

    @Test
    fun `the large target never grows past its token on a wide screen`() {
        val sizes = resolve(panelWidth = 850, regionHeight = 900)
        assertEquals(192, sizes.primaryWidth)
        assertEquals(192, sizes.secondaryWidth)
        assertEquals(120, sizes.height)
    }

    @Test
    fun `a long caption keeps its width and both buttons stay in one row`() {
        val sizes = resolve(panelWidth = 395, regionHeight = 622, large = germanLarge, base = germanBase)
        assertEquals(204, sizes.secondaryWidth)
        assertEquals(183, sizes.primaryWidth)
        assertTrue(sizes.largeText)
        assertTrue(sizes.primaryWidth + tokens.gap + sizes.secondaryWidth <= 395)
    }

    @Test
    fun `a quarter region drops to the ordinary caption and keeps tall buttons`() {
        val sizes = resolve(panelWidth = 189, regionHeight = 303)
        assertFalse(sizes.largeText)
        assertEquals(90, sizes.primaryWidth)
        assertEquals(90, sizes.secondaryWidth)
        assertEquals(106, sizes.height)
    }

    @Test
    fun `captions that cannot share a quarter region stand in two rows and leave room for the time`() {
        val sizes = resolve(panelWidth = 189, regionHeight = 303, large = germanLarge, base = germanBase)
        assertFalse(sizes.largeText)
        assertEquals(189, sizes.primaryWidth)
        assertEquals(189, sizes.secondaryWidth)
        assertEquals(64, sizes.height)
        assertTrue(2 * sizes.height + tokens.gap <= 303 / 2)
    }

    @Test
    fun `a low landscape quarter never goes below the ordinary touch target`() {
        assertEquals(48, resolve(panelWidth = 409, regionHeight = 89).height)
    }

    @Test
    fun `both buttons always fit the row they were sized for`() {
        for (width in 184..900) {
            val sizes = resolve(panelWidth = width, regionHeight = 400)
            assertTrue("width $width", sizes.primaryWidth + tokens.gap + sizes.secondaryWidth <= width)
        }
    }
}

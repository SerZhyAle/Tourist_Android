package com.sza.tourist.wear.ui.common

import android.graphics.Bitmap
import com.sza.tourist.wear.domain.model.WearThumbnail
import io.mockk.mockk
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * The caption-placement rule of the watch thumbnail cell, read without a composition.
 *
 * The cell asks two questions in sequence - does the screen put the caption over its group glyph, and
 * has the picture resolved - and only the pair decides where the name is drawn, so both are exercised
 * here together. The screen's statement about a resolved picture is passed as a plain flag: the rule that
 * derives it from a file type belongs to a file browser this product does not carry.
 */
class ThumbnailCellTest {

    private val ready = WearThumbnail.Ready(mockk<Bitmap>(relaxed = true))

    @Test
    fun `ready picture the screen marks as anonymous carries the caption`() {
        val layout = CellCaption(overGroupIcon = true, overReadyPicture = true)

        assertTrue(layout.overlaysPicture(ready))
    }

    @Test
    fun `ready picture the screen does not mark keeps the caption below it`() {
        val layout = CellCaption(overGroupIcon = true, overReadyPicture = false)

        assertFalse(layout.overlaysPicture(ready))
    }

    @Test
    fun `unresolved picture keeps the caption on its group glyph`() {
        val layout = CellCaption(overGroupIcon = true, overReadyPicture = true)

        assertTrue(layout.overlaysPicture(WearThumbnail.Loading))
        assertTrue(layout.overlaysPicture(WearThumbnail.Unavailable))
    }

    @Test
    fun `a screen that asked for neither overlay keeps every caption below the cell`() {
        val layout = CellCaption()

        assertFalse(layout.overlaysPicture(ready))
        assertFalse(layout.overlaysPicture(WearThumbnail.Unavailable))
    }
}

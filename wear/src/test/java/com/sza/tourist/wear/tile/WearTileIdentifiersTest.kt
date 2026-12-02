package com.sza.tourist.wear.tile

import com.sza.tourist.wear.domain.model.WearDestinationId
import com.sza.tourist.wear.domain.model.WearLaunchTarget
import org.junit.Assert.assertEquals
import org.junit.Test

/**
 * S2589: the two string ids the tile layer addresses things by.
 *
 * Both fail silently when they drift. An image id is written into the layout by one call and published in
 * the resources response by another, in a different file, and a mismatch draws nothing and reports no error.
 * A click id is how the renderer says which element was tapped, so two cells sharing one make a mis-routed
 * tap indistinguishable from a correct one in any later diagnosis.
 */
class WearTileIdentifiersTest {

    @Test
    fun `an image id is derived from the drawable it stands for`() {
        assertEquals("drawable_17", tileImageResourceId(17))
    }

    @Test
    fun `two drawables never share an image id`() {
        assertEquals(2, setOf(tileImageResourceId(17), tileImageResourceId(18)).size)
    }

    @Test
    fun `every destination gets a click id of its own`() {
        val ids = WearDestinationId.entries.map { WearLaunchTarget.Destination(it).clickId() }

        assertEquals(WearDestinationId.entries.size, ids.toSet().size)
    }
}

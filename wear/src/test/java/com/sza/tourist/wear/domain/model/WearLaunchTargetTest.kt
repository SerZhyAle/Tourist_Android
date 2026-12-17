package com.sza.tourist.wear.domain.model

import android.content.Intent
import com.sza.tourist.wear.domain.tourist.TouristMetricType
import io.mockk.every
import io.mockk.mockk
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

/**
 * S1955 / FMSAND-5669 / TOURST-0190: the launch wire format, tested from both ends at once.
 *
 * Trimmed to the targets this product carries: `Destination` and `TouristFocus`.
 */
class WearLaunchTargetTest {

    /** An `Intent` that remembers its extras, backed by [values] so a test can take them apart. */
    private fun intentBackedBy(values: MutableMap<String, Any?>): Intent {
        val intent = mockk<Intent>(relaxed = true)
        every { intent.putExtra(any<String>(), any<String>()) } answers {
            values[firstArg()] = arg<String?>(1)
            intent
        }
        every { intent.putExtra(any<String>(), any<Int>()) } answers {
            values[firstArg()] = arg<Int>(1)
            intent
        }
        every { intent.getStringExtra(any()) } answers { values[firstArg()] as? String }
        every { intent.getIntExtra(any(), any()) } answers { values[firstArg()] as? Int ?: arg(1) }
        return intent
    }

    private fun roundTrip(target: WearLaunchTarget): WearLaunchTarget? {
        val intent = intentBackedBy(mutableMapOf())
        target.writeTo(intent)
        return readWearLaunchTarget(intent)
    }

    @Test
    fun `every destination survives the round trip`() {
        WearDestinationId.entries.forEach { id ->
            val shape = WearLaunchTarget.Destination(id)
            assertEquals("$id must read back as itself", shape, roundTrip(shape))
        }
    }

    @Test
    fun `a destination this build does not have reads back nothing`() {
        val written = mutableMapOf<String, Any?>()
        WearLaunchTarget.Destination(WearDestinationId.TOURIST).writeTo(intentBackedBy(written))
        val renamed = written.mapValues { (_, value) ->
            if (value == WearDestinationId.TOURIST.name) "PROGRAM_FROM_A_LATER_BUILD" else value
        }.toMutableMap()

        assertNull(
            "an unknown destination must land on the ordinary launch, not on one the caller picked",
            readWearLaunchTarget(intentBackedBy(renamed)),
        )
    }

    @Test
    fun `a tourist focus survives the round trip`() {
        val shape = WearLaunchTarget.TouristFocus(TouristMetricType.PRESSURE)

        assertEquals(shape, roundTrip(shape))
    }

    @Test
    fun `a tourist focus on a metric this build does not have reads back nothing`() {
        val written = mutableMapOf<String, Any?>()
        WearLaunchTarget.TouristFocus(TouristMetricType.PRESSURE).writeTo(intentBackedBy(written))
        val renamed = written.mapValues { (_, value) ->
            if (value == TouristMetricType.PRESSURE.name) "METRIC_FROM_A_LATER_BUILD" else value
        }.toMutableMap()

        assertNull(readWearLaunchTarget(intentBackedBy(renamed)))
    }

    @Test
    fun `the launch extras of a tourist focus carry the mode and the metric`() {
        val texts = WearLaunchTarget.TouristFocus(TouristMetricType.SUN_TIME).extras().values
            .filterIsInstance<WearLaunchExtra.Text>()
            .map { it.value }

        assertEquals(listOf("tourist_focus", TouristMetricType.SUN_TIME.name), texts)
    }

    @Test
    fun `an intent carrying no extras reads back nothing`() {
        assertNull(
            "an ordinary launch must not be mistaken for a request to open something",
            readWearLaunchTarget(intentBackedBy(mutableMapOf())),
        )
    }
}

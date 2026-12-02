package com.sza.tourist.wear.complication

import android.content.res.Resources
import com.sza.tourist.wear.R
import com.sza.tourist.wear.domain.model.WearComplicationContent
import com.sza.tourist.wear.domain.model.WearComplicationKind
import com.sza.tourist.wear.domain.model.WearDestinationId
import com.sza.tourist.wear.domain.model.WearLaunchTarget
import io.mockk.every
import io.mockk.mockk
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

/**
 * S3404: localized complication text and accessibility descriptions read from [Resources].
 */
class WearComplicationTextFormatterTest {

    private val resources: Resources = mockk()
    private val formatter = WearComplicationTextFormatter(resources)

    @Test
    fun emptyContentRendersNothing() {
        assertNull(formatter.format(WearComplicationContent.Empty))
    }

    @Test
    fun touristProgramReadsLocalizedShortLongAndA11yText() {
        every { resources.getString(R.string.wear_complication_tourist_short) } returns "Tourist"
        every { resources.getString(R.string.wear_tourist_app) } returns "Tourist"
        every {
            resources.getString(R.string.wear_complication_open_program_a11y, "Tourist")
        } returns "Open Tourist"

        val target = WearLaunchTarget.Destination(WearDestinationId.TOURIST)
        val text = formatter.format(WearComplicationContent.ProgramLaunch(WearComplicationKind.TOURIST, target))

        assertEquals(WearComplicationText("Tourist", "Tourist", "Open Tourist", target), text)
    }

    @Test
    fun waterFlashlightProgramReadsLocalizedShortLongAndA11yText() {
        every { resources.getString(R.string.wear_complication_water_flashlight_short) } returns "Light"
        every { resources.getString(R.string.wear_water_flashlight_app) } returns "Water flashlight"
        every {
            resources.getString(R.string.wear_complication_open_program_a11y, "Water flashlight")
        } returns "Open Water flashlight"

        val target = WearLaunchTarget.Destination(WearDestinationId.WATER_FLASHLIGHT)
        val text = formatter.format(
            WearComplicationContent.ProgramLaunch(WearComplicationKind.WATER_FLASHLIGHT, target)
        )

        assertEquals(
            WearComplicationText("Light", "Water flashlight", "Open Water flashlight", target),
            text
        )
    }

    @Test
    fun sosProgramReadsLocalizedShortLongAndA11yText() {
        every { resources.getString(R.string.wear_complication_sos_short) } returns "SOS"
        every { resources.getString(R.string.wear_app_sos) } returns "SOS"
        every {
            resources.getString(R.string.wear_complication_open_program_a11y, "SOS")
        } returns "Open SOS"

        val target = WearLaunchTarget.Destination(WearDestinationId.SOS)
        val text = formatter.format(WearComplicationContent.ProgramLaunch(WearComplicationKind.SOS, target))

        assertEquals(WearComplicationText("SOS", "SOS", "Open SOS", target), text)
    }

    @Test
    fun stopwatchProgramReadsLocalizedShortLongAndA11yText() {
        every { resources.getString(R.string.wear_complication_stopwatch_short) } returns "Stopw."
        every { resources.getString(R.string.wear_app_stopwatch) } returns "Stopwatch"
        every {
            resources.getString(R.string.wear_complication_open_program_a11y, "Stopwatch")
        } returns "Open Stopwatch"

        val target = WearLaunchTarget.Destination(WearDestinationId.STOPWATCH)
        val text = formatter.format(WearComplicationContent.ProgramLaunch(WearComplicationKind.STOPWATCH, target))

        assertEquals(WearComplicationText("Stopw.", "Stopwatch", "Open Stopwatch", target), text)
    }
}

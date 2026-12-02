package com.sza.tourist.wear.complication

import android.content.res.Resources
import com.sza.tourist.wear.R
import com.sza.tourist.wear.domain.model.WearComplicationContent
import com.sza.tourist.wear.domain.model.WearComplicationKind
import com.sza.tourist.wear.domain.model.WearLaunchTarget

/** The text a complication renders, already in the watch's language. */
data class WearComplicationText(
    val shortText: String,
    val longText: String,
    val contentDescription: String,
    val launchTarget: WearLaunchTarget?
)

/**
 * S3404: turns semantic complication content into localized text.
 *
 * Lives beside the complication service because that is where a Context legitimately exists; the domain
 * use case that loads the content cannot read resources.
 */
class WearComplicationTextFormatter(private val resources: Resources) {

    /** Null for [WearComplicationContent.Empty]: the source renders nothing rather than a placeholder. */
    fun format(content: WearComplicationContent): WearComplicationText? = when (content) {
        WearComplicationContent.Empty -> null
        is WearComplicationContent.ProgramLaunch -> formatProgramLaunch(content)
    }

    private fun formatProgramLaunch(content: WearComplicationContent.ProgramLaunch): WearComplicationText {
        val shortRes = when (content.kind) {
            WearComplicationKind.TOURIST -> R.string.wear_complication_tourist_short
            WearComplicationKind.WATER_FLASHLIGHT -> R.string.wear_complication_water_flashlight_short
            WearComplicationKind.SOS -> R.string.wear_complication_sos_short
            WearComplicationKind.STOPWATCH -> R.string.wear_complication_stopwatch_short
        }
        val longRes = when (content.kind) {
            WearComplicationKind.TOURIST -> R.string.wear_tourist_app
            WearComplicationKind.WATER_FLASHLIGHT -> R.string.wear_water_flashlight_app
            WearComplicationKind.SOS -> R.string.wear_app_sos
            WearComplicationKind.STOPWATCH -> R.string.wear_app_stopwatch
        }
        val longText = resources.getString(longRes)
        return WearComplicationText(
            shortText = resources.getString(shortRes),
            longText = longText,
            contentDescription = resources.getString(R.string.wear_complication_open_program_a11y, longText),
            launchTarget = content.launchTarget
        )
    }
}

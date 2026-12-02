package com.sza.tourist.wear.domain.model

/**
 * S2047: representation of content rendered by Wear OS launch complications.
 *
 * S3404: variants carry meaning, never display text. The domain has no Context, so text built here
 * cannot be localized; [com.sza.tourist.wear.complication.WearComplicationTextFormatter] turns these
 * into localized strings.
 */
sealed interface WearComplicationContent {

    data class ProgramLaunch(
        val kind: WearComplicationKind,
        val launchTarget: WearLaunchTarget
    ) : WearComplicationContent

    /** Indicates the program is withheld in the current variant and renders no complication data. */
    data object Empty : WearComplicationContent
}

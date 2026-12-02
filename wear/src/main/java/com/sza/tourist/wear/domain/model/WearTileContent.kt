package com.sza.tourist.wear.domain.model

/**
 * S1955 / S2511: the states a Wear OS tile can draw.
 *
 * Trimmed to the kit: FastMediaSorter's assigned, unassigned, target-missing and favourites-empty
 * states belong to sorter resource/stream/favourites tiles this product does not carry.
 */
sealed interface WearTileContent {

    /**
     * S2511: a grid of shortcuts.
     *
     * Its entries come from [com.sza.tourist.wear.domain.catalog.WearAppCatalog], so it has no
     * unassigned state and cannot be emptied by the user.
     *
     * S3555: [running] is the long-running program in progress, so the tile can lead back to it;
     * null while nothing runs, which draws the plain grid.
     */
    data class Shortcuts(
        val entries: List<WearTileShortcut>,
        val running: WearTileRunningProgram? = null
    ) : WearTileContent
}

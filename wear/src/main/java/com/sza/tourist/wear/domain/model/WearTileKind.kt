package com.sza.tourist.wear.domain.model

/**
 * S1955 / S2511: the kinds of tile this watch app offers in the system carousel.
 *
 * Trimmed to the kit: FastMediaSorter's resource, stream, favourites and sections tiles belong to
 * sorter surfaces this product does not carry.
 */
enum class WearTileKind {
    /**
     * S2511: a grid of the watch's mini-programs.
     *
     * Carries no assignment: adding the tile to the carousel pins the kit catalog directly, and the
     * grid's contents come from [com.sza.tourist.wear.domain.catalog.WearAppCatalog].
     */
    PROGRAMS
}

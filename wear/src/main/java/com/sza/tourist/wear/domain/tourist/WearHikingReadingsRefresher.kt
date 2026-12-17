package com.sza.tourist.wear.domain.tourist

/**
 * FMSAND-5669 / TOURST-0190: asks every surface showing a hiking reading to redraw now, so the face catches up the
 * moment the wearer leaves Tourist instead of at the next poll.
 *
 * Bound in `WearTouristModule`: Tourist ships the dashboard and hiking complications in both editions.
 */
interface WearHikingReadingsRefresher {
    fun requestRefresh()
}

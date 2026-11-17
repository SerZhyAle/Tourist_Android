package com.sza.tourist.domain.model

/**
 * S4012: a connected watch the phone may offer Tourist's watch app and watch face to.
 *
 * [watchAppInstalled] is true only when the watch advertises the app's capability; the face ships as
 * its own package with no capability of its own, so it is always offered.
 */
data class WatchInstallOffer(
    val watchName: String,
    val watchAppInstalled: Boolean,
)

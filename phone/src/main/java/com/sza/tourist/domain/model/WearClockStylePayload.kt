package com.sza.tourist.domain.model

import com.google.gson.annotations.SerializedName

/**
 * S3557: the clock style the Settings picker chose, sent to the watch face and the watch app backdrop.
 *
 * Keys are pinned because the phone ships minified while the watch keeps its own unobfuscated copy of
 * this contract (S1631); the watch declaration must stay a mirror of this one. Every field is nullable
 * with a null default so an older or newer peer that omits a key decodes to "keep your own value"
 * instead of a Gson-zeroed primitive.
 *
 * TOURST-0133: this product sends only the typeface, the seconds flag, the wave palette and the send time.
 * FastMediaSorter's remaining keys (dial colour, wallpaper tuning, launcher backdrop) belong to its phone
 * launcher, which this product does not have; they stay in the declaration so the watch reads one contract,
 * and a key left null reads on the watch as its own default.
 */
data class WearClockStylePayload(
    @SerializedName("secondsVisible") val secondsVisible: Boolean? = null,
    // ARGB; null means the dial follows the theme colour rather than a picked one.
    @SerializedName("dialColor") val dialColor: Int? = null,
    @SerializedName("dialTypeface") val dialTypeface: String? = null,
    @SerializedName("animationPalette") val animationPalette: String? = null,
    @SerializedName("wallpaperIntensity") val wallpaperIntensity: Float? = null,
    @SerializedName("wallpaperAnimationSpeed") val wallpaperAnimationSpeed: Float? = null,
    @SerializedName("wallpaperParticleDensity") val wallpaperParticleDensity: Float? = null,
    // S3707: the watch background mode matching a launcher wallpaper; this product has no launcher, so it
    // is never set and the watch resolves FOLLOW_PHONE to the branded animation.
    @SerializedName("launcherBackdrop") val launcherBackdrop: String? = null,
    @SerializedName("sentAt") val sentAt: Long? = null,
)

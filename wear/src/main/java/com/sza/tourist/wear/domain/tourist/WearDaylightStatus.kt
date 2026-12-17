package com.sza.tourist.wear.domain.tourist

/**
 * Polar solar classification for high-latitude dates where the sun does not cross
 * the official horizon (90.833 deg zenith).
 */
enum class WearPolarSolarState {
    NORMAL,
    POLAR_DAY,
    POLAR_NIGHT,
}

/**
 * Current solar phase derived from official sunrise/sunset and civil twilight (96 deg zenith).
 */
enum class WearDaylightPhase {
    DAYLIGHT,
    CIVIL_TWILIGHT_DUSK,
    CIVIL_TWILIGHT_DAWN,
    NIGHT,
    POLAR_DAY,
    POLAR_NIGHT,
}

/**
 * Out-and-back turn-back guidance against official sunset during an active daylight trip.
 * Assumes return takes as long as the elapsed walk so far.
 */
sealed interface WearTurnBackHint {
    val turnBackMillis: Long

    data class TurnBackBy(override val turnBackMillis: Long) : WearTurnBackHint

    data class PastTurnBack(override val turnBackMillis: Long) : WearTurnBackHint
}

/**
 * Offline daylight, civil twilight, low-light cue, Lights shortcut, and turn-back snapshot.
 */
data class WearDaylightStatus(
    val sunriseMillis: Long?,
    val sunsetMillis: Long?,
    val civilDawnMillis: Long?,
    val civilDuskMillis: Long?,
    val nextSunriseMillis: Long?,
    val nextCivilDawnMillis: Long?,
    val polarState: WearPolarSolarState,
    val phase: WearDaylightPhase,
    val isDaylight: Boolean,
    val countdownMillis: Long?,
    val remainingCivilTwilightMillis: Long?,
    val isLowLight: Boolean,
    val showLightsShortcut: Boolean,
    val turnBackHint: WearTurnBackHint?,
)

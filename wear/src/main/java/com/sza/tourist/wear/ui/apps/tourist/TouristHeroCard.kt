package com.sza.tourist.wear.ui.apps.tourist

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.drawscope.rotate
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.wear.compose.material.MaterialTheme
import androidx.wear.compose.material.Text
import com.sza.tourist.wear.R
import com.sza.tourist.wear.core.util.WearUnitScale
import com.sza.tourist.wear.domain.tourist.TouristMetricType
import com.sza.tourist.wear.domain.tourist.WearTouristState
import com.sza.tourist.wear.ui.common.LocalWearDateTimeFormatter
import com.sza.tourist.wear.ui.common.LocalWearUnitSystem
import com.sza.tourist.wear.ui.common.StandardWearCard
import com.sza.tourist.wear.ui.common.WearCardDefaultPadding
import com.sza.tourist.wear.ui.common.WearFitText
import com.sza.tourist.wear.ui.common.WearHeroShape
import com.sza.tourist.wear.ui.theme.WearAppTheme
import java.util.Locale

// The card contributes the standard 10/8 inset, so only the missing 4dp of the panel's original
// 12dp vertical breathing room is added back here - the focal digit keeps the height it was read at.
private val HERO_INNER_PADDING = 4.dp
private val COMPACT_LOCKED_CARD_PADDING = PaddingValues(horizontal = 8.dp, vertical = 4.dp)
// S4742: pulls the top-end lock glyph clear of the 20dp WearHeroShape corner arc and the round bezel clip.
private val LOCK_INSET_TOP = 6.dp
private val LOCK_INSET_END = 8.dp
private val NEEDLE_SIZE = 64.dp
private val COMPACT_NEEDLE_SIZE = 40.dp
private const val NEEDLE_BASE_FRACTION = 0.22f
private const val NEEDLE_PIVOT_FRACTION = 0.10f

/**
 * S3007 / S3015: Hero card displaying the primary active telemetry metric in large focal typography.
 */
@Composable
fun TouristHeroCard(
    state: WearTouristState,
    isMetric: Boolean,
    isScreenLocked: Boolean,
    onLockScreen: () -> Unit,
    modifier: Modifier = Modifier,
    compactLocked: Boolean = false,
) {
    val lockDescription = stringResource(R.string.wear_tourist_lock_screen)
    val cardPadding = if (compactLocked) COMPACT_LOCKED_CARD_PADDING else WearCardDefaultPadding
    val innerVerticalPadding = if (compactLocked) 0.dp else HERO_INNER_PADDING
    StandardWearCard(
        modifier = modifier,
        cornerShape = WearHeroShape,
        contentPadding = cardPadding,
    ) {
        // The lock rides on the reading itself, so the panel the owner is watching carries its own
        // control; while locked it disappears, since only a hardware key ends the lock. The box keeps
        // the reading centred while the lock stays pinned to the corner of the same area.
        Box(
            modifier = Modifier
                .fillMaxWidth()
                .padding(vertical = innerVerticalPadding),
            contentAlignment = Alignment.Center,
        ) {
            if (!isScreenLocked) {
                Text(
                    text = "🔒",
                    style = MaterialTheme.typography.body2,
                    modifier = Modifier
                        .align(Alignment.TopEnd)
                        .padding(top = LOCK_INSET_TOP, end = LOCK_INSET_END)
                        .clickable(onClick = onLockScreen)
                        .semantics { contentDescription = lockDescription },
                )
            }
            Column(
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.Center,
            ) {
                when (state.focusedMetric) {
                    TouristMetricType.SPEED -> HeroSpeedView(state, isMetric, compactLocked)
                    TouristMetricType.ALTITUDE -> {
                        HeroAltitudeView(state, isMetric, compactLocked)
                        HeroEllipsoidNote(state)
                    }
                    TouristMetricType.COMPASS -> HeroCompassView(state, compactLocked)
                    TouristMetricType.COORDINATES -> HeroCoordinatesView(state, compactLocked)
                    TouristMetricType.SATELLITES -> HeroSatellitesView(state, compactLocked)
                    TouristMetricType.STEPS -> HeroStepsView(state, compactLocked)
                    TouristMetricType.TRIP_DISTANCE -> HeroTripDistanceView(state, isMetric, compactLocked)
                    TouristMetricType.SUN_TIME -> HeroSunTimeView(state, compactLocked)
                    TouristMetricType.HEART_RATE -> HeroHeartRateView(state, compactLocked)
                    TouristMetricType.BODY_TEMPERATURE -> HeroBodyTemperatureView(state, compactLocked)
                    TouristMetricType.PRESSURE,
                    TouristMetricType.BAROMETRIC_ALTITUDE,
                    TouristMetricType.ELEVATION_GAIN_LOSS,
                    TouristMetricType.SLOPE,
                    TouristMetricType.ELAPSED_TIME,
                    TouristMetricType.MOVING_TIME,
                    TouristMetricType.AVERAGE_PACE,
                    TouristMetricType.CADENCE,
                    TouristMetricType.GPS_ACCURACY,
                    TouristMetricType.COURSE,
                    TouristMetricType.DECLINATION,
                    TouristMetricType.LEVEL,
                    TouristMetricType.LIGHT,
                    TouristMetricType.MAGNETIC_FIELD,
                    TouristMetricType.WIND,
                    TouristMetricType.FEELS_LIKE,
                    TouristMetricType.HUMIDITY,
                    TouristMetricType.UV_INDEX,
                    TouristMetricType.PRECIPITATION_PROBABILITY,
                    TouristMetricType.CLOUD_COVER,
                    TouristMetricType.VISIBILITY,
                    -> HeroExtraMetricView(state.focusedMetric, state, isMetric)
                }
            }
        }
    }
}

@Composable
private fun HeroMetricLabel(
    text: String,
    color: Color,
    compactLocked: Boolean,
) {
    val base = if (compactLocked) MaterialTheme.typography.caption3 else MaterialTheme.typography.caption2
    WearFitText(
        text = text,
        style = base.copy(color = color),
        textAlign = TextAlign.Center,
    )
}

@Composable
private fun heroFocalStyle(compactLocked: Boolean): TextStyle =
    if (compactLocked) MaterialTheme.typography.title1 else MaterialTheme.typography.display2

@Composable
private fun heroUnitStyle(compactLocked: Boolean): TextStyle =
    if (compactLocked) MaterialTheme.typography.caption3 else MaterialTheme.typography.caption2

@Composable
private fun HeroSpeedView(state: WearTouristState, isMetric: Boolean, compactLocked: Boolean) {
    HeroMetricLabel(
        text = stringResource(R.string.wear_tourist_metric_speed),
        color = WearAppTheme.colors.touristAccent,
        compactLocked = compactLocked,
    )
    val rawSpeed = state.speedKmh
    val (speedVal, unit) = if (rawSpeed != null) {
        if (isMetric) {
            Pair(formatDecimal(rawSpeed.toDouble(), 1), stringResource(R.string.wear_tourist_unit_kmh))
        } else {
            Pair(
                formatDecimal(WearUnitScale.kmhToMph(rawSpeed.toDouble()), 1),
                stringResource(R.string.wear_tourist_unit_mph),
            )
        }
    } else {
        val fallbackUnit = if (isMetric) {
            stringResource(R.string.wear_tourist_unit_kmh)
        } else {
            stringResource(R.string.wear_tourist_unit_mph)
        }
        Pair("--", fallbackUnit)
    }
    Text(
        text = speedVal,
        style = heroFocalStyle(compactLocked),
        fontWeight = FontWeight.Bold,
        color = MaterialTheme.colors.onSurface,
    )
    Text(
        text = unit,
        style = heroUnitStyle(compactLocked),
        color = MaterialTheme.colors.onSurfaceVariant,
    )
    val maxVal = if (isMetric) {
        state.maxSpeedKmh.toDouble()
    } else {
        WearUnitScale.kmhToMph(state.maxSpeedKmh.toDouble())
    }
    Text(
        text = stringResource(R.string.wear_tourist_detail_max_speed, formatDecimal(maxVal, 1), unit),
        style = MaterialTheme.typography.caption3,
        color = MaterialTheme.colors.onSurfaceVariant,
    )
}

@Composable
private fun HeroAltitudeView(state: WearTouristState, isMetric: Boolean, compactLocked: Boolean) {
    HeroMetricLabel(
        text = stringResource(R.string.wear_tourist_metric_altitude),
        color = WearAppTheme.colors.touristAccent,
        compactLocked = compactLocked,
    )
    val rawAlt = state.altitudeMeters
    val (altVal, unit) = if (rawAlt != null) {
        if (isMetric) {
            Pair(rawAlt.toInt().toString(), stringResource(R.string.wear_tourist_unit_meters))
        } else {
            Pair(
                WearUnitScale.metresToFeet(rawAlt).toInt().toString(),
                stringResource(R.string.wear_tourist_unit_feet),
            )
        }
    } else {
        val fallbackUnit = if (isMetric) {
            stringResource(R.string.wear_tourist_unit_meters)
        } else {
            stringResource(R.string.wear_tourist_unit_feet)
        }
        Pair("--", fallbackUnit)
    }
    Text(
        text = altVal,
        style = heroFocalStyle(compactLocked),
        fontWeight = FontWeight.Bold,
        color = MaterialTheme.colors.onSurface,
    )
    Text(
        text = unit,
        style = heroUnitStyle(compactLocked),
        color = MaterialTheme.colors.onSurfaceVariant,
    )
}

@Composable
private fun HeroCompassView(state: WearTouristState, compactLocked: Boolean) {
    HeroMetricLabel(
        text = stringResource(R.string.wear_tourist_metric_compass),
        color = WearAppTheme.colors.touristAccent,
        compactLocked = compactLocked,
    )
    val azimuth = state.azimuthDegrees
    val heading = azimuth?.toInt()?.toString() ?: "--"
    val cardinal = state.cardinalDirection?.let { cardinalPointLabel(it) }.orEmpty()
    CompassNeedle(
        azimuthDegrees = azimuth ?: 0f,
        needleSize = if (compactLocked) COMPACT_NEEDLE_SIZE else NEEDLE_SIZE,
    )
    Text(
        text = "$heading° $cardinal",
        style = if (compactLocked) MaterialTheme.typography.title3 else MaterialTheme.typography.title2,
        fontWeight = FontWeight.Bold,
        color = MaterialTheme.colors.onSurface,
    )
    if (!state.hasCompassSensor) {
        Text(
            text = stringResource(R.string.wear_tourist_sensor_unavailable),
            style = heroUnitStyle(compactLocked),
            color = MaterialTheme.colors.onSurfaceVariant,
        )
    }
}

/**
 * The needle is rotated against the azimuth, the way the phone's launcher widget rotates its compass
 * rose: a bare heading number carries no direction at the glance this screen is read in.
 */
@Composable
private fun CompassNeedle(
    azimuthDegrees: Float,
    modifier: Modifier = Modifier,
    needleSize: Dp = NEEDLE_SIZE,
) {
    // The draw scope is not a composable scope, so the three tones are read before the canvas runs.
    val northColor = WearAppTheme.colors.compassNorth
    val southColor = WearAppTheme.colors.compassSouth
    val pivotColor = MaterialTheme.colors.onSurface
    // The canvas redraws at compass sensor rate, so the two paths are reused instead of allocated
    // per frame.
    val northPath = remember { Path() }
    val southPath = remember { Path() }
    Canvas(modifier = modifier.size(needleSize)) {
        val centre = Offset(size.width / 2f, size.height / 2f)
        val radius = size.minDimension / 2f
        val halfBase = radius * NEEDLE_BASE_FRACTION
        northPath.reset()
        northPath.moveTo(centre.x, centre.y - radius)
        northPath.lineTo(centre.x - halfBase, centre.y)
        northPath.lineTo(centre.x + halfBase, centre.y)
        northPath.close()
        southPath.reset()
        southPath.moveTo(centre.x, centre.y + radius)
        southPath.lineTo(centre.x - halfBase, centre.y)
        southPath.lineTo(centre.x + halfBase, centre.y)
        southPath.close()
        rotate(degrees = -azimuthDegrees, pivot = centre) {
            drawPath(path = northPath, color = northColor)
            drawPath(path = southPath, color = southColor)
        }
        drawCircle(color = pivotColor, radius = radius * NEEDLE_PIVOT_FRACTION, center = centre)
    }
}

@Composable
private fun HeroBodyTemperatureView(state: WearTouristState, compactLocked: Boolean) {
    HeroMetricLabel(
        text = stringResource(R.string.wear_tourist_metric_body_temperature),
        color = WearAppTheme.colors.touristAccent,
        compactLocked = compactLocked,
    )
    Text(
        text = state.bodyTemperatureCelsius?.let { formatDecimal(it.toDouble(), 1) } ?: "--",
        style = heroFocalStyle(compactLocked),
        fontWeight = FontWeight.Bold,
        color = MaterialTheme.colors.onSurface,
    )
    Text(
        text = stringResource(R.string.wear_tourist_unit_celsius),
        style = heroUnitStyle(compactLocked),
        color = MaterialTheme.colors.onSurfaceVariant,
    )
}

@Composable
private fun HeroCoordinatesView(state: WearTouristState, compactLocked: Boolean) {
    HeroMetricLabel(
        text = stringResource(R.string.wear_tourist_metric_coordinates),
        color = WearAppTheme.colors.touristAccent,
        compactLocked = compactLocked,
    )
    val lat = state.latitude
    val lon = state.longitude
    if (lat != null && lon != null) {
        Text(
            text = String.format(Locale.US, "%.4f°", lat),
            style = MaterialTheme.typography.title3,
            fontWeight = FontWeight.SemiBold,
            color = MaterialTheme.colors.onSurface,
        )
        Text(
            text = String.format(Locale.US, "%.4f°", lon),
            style = MaterialTheme.typography.title3,
            fontWeight = FontWeight.SemiBold,
            color = MaterialTheme.colors.onSurface,
        )
    } else {
        Text(
            text = stringResource(coordinatesMissingTextRes(state)),
            style = MaterialTheme.typography.body1,
            color = MaterialTheme.colors.onSurfaceVariant,
        )
    }
}

@Composable
private fun HeroSatellitesView(state: WearTouristState, compactLocked: Boolean) {
    HeroMetricLabel(
        text = stringResource(R.string.wear_tourist_metric_satellites),
        color = WearAppTheme.colors.touristAccent,
        compactLocked = compactLocked,
    )
    if (state.isApproximateLocationOnly) {
        Text(
            text = stringResource(R.string.wear_tourist_precise_needed),
            style = MaterialTheme.typography.body1,
            color = MaterialTheme.colors.onSurfaceVariant,
        )
        return
    }
    val used = state.usedSatellites ?: 0
    val total = state.satelliteCount ?: 0
    Text(
        text = "$used / $total",
        style = heroFocalStyle(compactLocked),
        fontWeight = FontWeight.Bold,
        color = if (state.hasGpsFix) WearAppTheme.colors.gpsFix else MaterialTheme.colors.onSurface,
    )
    Text(
        text = if (state.hasGpsFix) "GNSS 3D Fix" else stringResource(R.string.wear_tourist_no_fix),
        style = heroUnitStyle(compactLocked),
        color = MaterialTheme.colors.onSurfaceVariant,
    )
}

@Composable
private fun HeroStepsView(state: WearTouristState, compactLocked: Boolean) {
    HeroMetricLabel(
        text = stringResource(R.string.wear_tourist_metric_steps),
        color = WearAppTheme.colors.touristAccent,
        compactLocked = compactLocked,
    )
    Text(
        text = "${state.stepCount}",
        style = heroFocalStyle(compactLocked),
        fontWeight = FontWeight.Bold,
        color = MaterialTheme.colors.onSurface,
    )
    Text(
        text = stringResource(R.string.wear_tourist_metric_steps),
        style = heroUnitStyle(compactLocked),
        color = MaterialTheme.colors.onSurfaceVariant,
    )
}

@Composable
private fun HeroTripDistanceView(state: WearTouristState, isMetric: Boolean, compactLocked: Boolean) {
    HeroMetricLabel(
        text = stringResource(R.string.wear_tourist_metric_trip),
        color = WearAppTheme.colors.touristAccent,
        compactLocked = compactLocked,
    )
    val distMeters = state.tripDistanceMeters
    // Below the large unit the reading switches to the small one, or a short walk reads as a zero.
    val (distVal, unit) = if (isMetric) {
        val kilometres = WearUnitScale.metresToKilometres(distMeters)
        if (kilometres >= 1.0) {
            Pair(
                formatDecimal(kilometres, 2),
                stringResource(R.string.wear_tourist_unit_km),
            )
        } else {
            Pair(distMeters.toInt().toString(), stringResource(R.string.wear_tourist_unit_meters))
        }
    } else {
        val miles = WearUnitScale.metresToMiles(distMeters)
        if (miles >= 1.0) {
            Pair(formatDecimal(miles, 2), stringResource(R.string.wear_tourist_unit_miles))
        } else {
            Pair(
                WearUnitScale.metresToFeet(distMeters).toInt().toString(),
                stringResource(R.string.wear_tourist_unit_feet),
            )
        }
    }
    Text(
        text = distVal,
        style = heroFocalStyle(compactLocked),
        fontWeight = FontWeight.Bold,
        color = MaterialTheme.colors.onSurface,
    )
    Text(
        text = unit,
        style = heroUnitStyle(compactLocked),
        color = MaterialTheme.colors.onSurfaceVariant,
    )
}

@Composable
private fun HeroSunTimeView(state: WearTouristState, compactLocked: Boolean) {
    HeroMetricLabel(
        text = stringResource(R.string.wear_tourist_metric_sun),
        color = WearAppTheme.colors.touristAccent,
        compactLocked = compactLocked,
    )
    // The clock length and the AM/PM marker are the watch seam's decision, so this delegates to it.
    val formatter = LocalWearDateTimeFormatter.current
    val system = LocalWearUnitSystem.current
    val sunriseStr = state.sunriseMillis?.let { formatter.formatTime(it, system) } ?: "--:--"
    val sunsetStr = state.sunsetMillis?.let { formatter.formatTime(it, system) } ?: "--:--"
    Row(
        horizontalArrangement = Arrangement.spacedBy(12.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Column(horizontalAlignment = Alignment.CenterHorizontally) {
            Text(
                text = "☀️ " + stringResource(R.string.wear_tourist_sunrise),
                style = MaterialTheme.typography.caption3,
                color = WearAppTheme.colors.sunrise,
            )
            Text(sunriseStr, style = MaterialTheme.typography.body1, fontWeight = FontWeight.Bold)
        }
        Column(horizontalAlignment = Alignment.CenterHorizontally) {
            Text(
                text = "🌙 " + stringResource(R.string.wear_tourist_sunset),
                style = MaterialTheme.typography.caption3,
                color = WearAppTheme.colors.sunset,
            )
            Text(sunsetStr, style = MaterialTheme.typography.body1, fontWeight = FontWeight.Bold)
        }
    }
}

@Composable
private fun HeroHeartRateView(state: WearTouristState, compactLocked: Boolean) {
    HeroMetricLabel(
        text = stringResource(R.string.wear_tourist_metric_heart_rate),
        color = WearAppTheme.colors.heartRate,
        compactLocked = compactLocked,
    )
    val bpm = state.heartRateBpm
    Text(
        text = bpm?.toString() ?: "--",
        style = heroFocalStyle(compactLocked),
        fontWeight = FontWeight.Bold,
        color = MaterialTheme.colors.onSurface,
    )
    Text(
        text = stringResource(R.string.wear_tourist_unit_bpm),
        style = heroUnitStyle(compactLocked),
        color = MaterialTheme.colors.onSurfaceVariant,
    )
}

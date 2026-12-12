package com.sza.tourist.wear.ui.apps.stopwatch

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.wear.compose.material.ButtonDefaults
import androidx.wear.compose.material.MaterialTheme
import androidx.wear.compose.material.Text
import com.sza.tourist.wear.R
import com.sza.tourist.wear.domain.stopwatch.WearStopwatchParticipant
import com.sza.tourist.wear.domain.stopwatch.WearStopwatchState
import com.sza.tourist.wear.domain.stopwatch.WearStopwatchTimeFormatter
import com.sza.tourist.wear.ui.common.RectangularButton
import com.sza.tourist.wear.ui.common.WearFitText

private val REGION_GAP = 2.dp
private val REGION_PADDING = 2.dp
private val HEADER_GAP = 4.dp

/** Line heights of the packed regions, in shares of the type size: digits need no more than their own size. */
private const val READING_LINE = 1f
private const val CAPTION_LINE = 1.1f

/** Two regions per row once there are four of them; below that a region owns the full width. */
private const val QUAD_COLUMNS = 2
private const val QUAD_COUNT = 4
private const val PAIR_COUNT = 2

/**
 * The participant regions, one per independent measurement.
 *
 * Laid out inside the square the caller hands down rather than across the full width: on a round
 * display the corners of a full-width two-by-two grid stand off the glass, and a button that cannot be
 * pressed is worse than a smaller one that can (strategic §7).
 */
@Composable
internal fun WearStopwatchRegions(
    state: WearStopwatchState,
    nowMillis: Long,
    onStartOrLap: (Int) -> Unit,
    onStopOrReset: (Int) -> Unit,
    modifier: Modifier = Modifier
) {
    val participants = state.participants
    Column(
        modifier = modifier.fillMaxSize(),
        verticalArrangement = Arrangement.spacedBy(REGION_GAP),
        horizontalAlignment = Alignment.CenterHorizontally
    ) {
        when (participants.size) {
            QUAD_COUNT -> participants.chunked(QUAD_COLUMNS).forEach { pair ->
                Row(
                    modifier = Modifier.fillMaxWidth().weight(1f),
                    horizontalArrangement = Arrangement.spacedBy(REGION_GAP)
                ) {
                    pair.forEach { participant ->
                        RowRegion(participant, nowMillis, participants.size, onStartOrLap, onStopOrReset)
                    }
                }
            }

            else -> participants.forEach { participant ->
                ColumnRegion(participant, nowMillis, participants.size, onStartOrLap, onStopOrReset)
            }
        }
    }
}

@Composable
private fun RowScope.RowRegion(
    participant: WearStopwatchParticipant,
    nowMillis: Long,
    participantCount: Int,
    onStartOrLap: (Int) -> Unit,
    onStopOrReset: (Int) -> Unit
) {
    WearStopwatchRegion(
        participant = participant,
        nowMillis = nowMillis,
        participantCount = participantCount,
        onStartOrLap = onStartOrLap,
        onStopOrReset = onStopOrReset,
        modifier = Modifier.weight(1f)
    )
}

@Composable
private fun ColumnScope.ColumnRegion(
    participant: WearStopwatchParticipant,
    nowMillis: Long,
    participantCount: Int,
    onStartOrLap: (Int) -> Unit,
    onStopOrReset: (Int) -> Unit
) {
    WearStopwatchRegion(
        participant = participant,
        nowMillis = nowMillis,
        participantCount = participantCount,
        onStartOrLap = onStartOrLap,
        onStopOrReset = onStopOrReset,
        modifier = Modifier.fillMaxWidth().weight(1f)
    )
}

/**
 * One participant: its reading, how many laps it holds and its two buttons.
 *
 * TOURST-0175 (owner, 2026-12-12): Lap and Stop are pressed on the run and without looking, so the text
 * takes the lines it needs and the buttons take all the height that is left. Two participants put the
 * number and the laps beside the reading, four put them on one line above it: as lines of their own they
 * left a button about 19 dp tall on a 227 dp watch.
 *
 * The primary button's WORD carries the running state - `Lap` while it runs, `Start` while it does not -
 * so the two states are told apart without relying on colour (strategic §3.2).
 */
@Composable
private fun WearStopwatchRegion(
    participant: WearStopwatchParticipant,
    nowMillis: Long,
    participantCount: Int,
    onStartOrLap: (Int) -> Unit,
    onStopOrReset: (Int) -> Unit,
    modifier: Modifier = Modifier
) {
    Column(
        modifier = modifier.padding(REGION_PADDING),
        verticalArrangement = Arrangement.Center,
        horizontalAlignment = Alignment.CenterHorizontally
    ) {
        when (participantCount) {
            1 -> {
                RegionReading(participant, nowMillis, participantCount)
                RegionLaps(participant)
            }

            PAIR_COUNT -> RegionHeaderRow {
                RegionNumber(participant)
                // The captions are measured first and the reading shrinks into the rest: at a large system
                // font scale a smaller time is still a time, a cut lap count is not a number any more.
                RegionReading(participant, nowMillis, participantCount, Modifier.weight(1f, fill = false))
                RegionLaps(participant)
            }

            else -> {
                RegionHeaderRow {
                    RegionNumber(participant)
                    RegionLaps(participant, Modifier.weight(1f, fill = false))
                }
                RegionReading(participant, nowMillis, participantCount)
            }
        }
        Row(
            modifier = Modifier.fillMaxWidth().weight(1f).padding(top = REGION_GAP),
            horizontalArrangement = Arrangement.spacedBy(REGION_GAP)
        ) {
            RegionButton(
                label = if (participant.isRunning) {
                    stringResource(R.string.wear_stopwatch_lap)
                } else {
                    stringResource(R.string.wear_stopwatch_start)
                },
                onClick = { onStartOrLap(participant.index) },
                modifier = Modifier.weight(1f)
            )
            RegionButton(
                label = if (participant.isRunning) {
                    stringResource(R.string.wear_stopwatch_stop)
                } else {
                    stringResource(R.string.wear_stopwatch_reset)
                },
                onClick = { onStopOrReset(participant.index) },
                colorsAreSecondary = true,
                modifier = Modifier.weight(1f)
            )
        }
    }
}

@Composable
private fun RegionHeaderRow(content: @Composable RowScope.() -> Unit) {
    Row(
        horizontalArrangement = Arrangement.spacedBy(HEADER_GAP),
        verticalAlignment = Alignment.CenterVertically,
        content = content
    )
}

@Composable
private fun RegionNumber(participant: WearStopwatchParticipant) {
    Text(
        text = stringResource(R.string.wear_stopwatch_participant_short, participant.index + 1),
        style = MaterialTheme.typography.caption2.tight(CAPTION_LINE),
        maxLines = 1
    )
}

@Composable
private fun RegionLaps(participant: WearStopwatchParticipant, modifier: Modifier = Modifier) {
    if (participant.laps.isEmpty()) return
    // In a quarter region the longer captions leave no room for the count itself, so they shrink.
    WearFitText(
        text = stringResource(R.string.wear_stopwatch_laps_count, participant.laps.size),
        style = MaterialTheme.typography.caption2.tight(CAPTION_LINE),
        modifier = modifier
    )
}

// S3362: the reading is the one thing on this screen that has to stay whole, and it is the one
// thing that cannot get a bigger box - the regions are sized by the round glass. At a large
// system font scale the widest form (H:MM:SS.hh at four participants, or display2 at one) was
// cut mid-digit, which is Wear OS review item WO-V1. It shrinks to fit instead, keyed on the
// LENGTH of the reading so a tick does not restart the search every frame.
@Composable
private fun RegionReading(
    participant: WearStopwatchParticipant,
    nowMillis: Long,
    participantCount: Int,
    modifier: Modifier = Modifier
) {
    val reading = WearStopwatchTimeFormatter.format(participant.elapsedAt(nowMillis))
    WearFitText(
        text = reading,
        style = readingStyleFor(participantCount),
        modifier = modifier,
        textAlign = TextAlign.Center,
        sizeKey = reading.length
    )
}

@Composable
private fun RegionButton(
    label: String,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    colorsAreSecondary: Boolean = false
) {
    RectangularButton(
        onClick = onClick,
        modifier = modifier.fillMaxHeight(),
        colors = if (colorsAreSecondary) {
            ButtonDefaults.secondaryButtonColors()
        } else {
            ButtonDefaults.primaryButtonColors()
        }
    ) {
        // S3362: same failure as the reading above, one size down - a four-region cell is about a
        // third of the glass wide and holds two of these, so a font scale of 1.24 turns "Reset" into
        // a cut word. The label shrinks inside the button rather than the button growing, because the
        // grid it sits in is sized by the display.
        WearFitText(text = label, style = MaterialTheme.typography.button)
    }
}

@Composable
private fun readingStyleFor(participantCount: Int): TextStyle = when (participantCount) {
    1 -> MaterialTheme.typography.display2
    PAIR_COUNT -> MaterialTheme.typography.title2.tight(READING_LINE)
    else -> MaterialTheme.typography.title3.tight(READING_LINE)
}

/** Drops the line spacing a single line does not need: on a 192 dp watch it was half of a button's height. */
private fun TextStyle.tight(line: Float): TextStyle = copy(lineHeight = fontSize * line)

package com.sza.tourist.wear.ui.apps.stopwatch

import android.Manifest
import android.os.Build
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.unit.dp
import androidx.hilt.navigation.compose.hiltViewModel
import androidx.lifecycle.compose.LifecycleStartEffect
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.wear.compose.material.ButtonDefaults
import androidx.wear.compose.material.MaterialTheme
import com.sza.tourist.wear.R
import com.sza.tourist.wear.domain.stopwatch.WearStopwatchResultLabels
import com.sza.tourist.wear.domain.stopwatch.WearStopwatchResultRenderer
import com.sza.tourist.wear.ui.common.KeepScreenOnEffect
import com.sza.tourist.wear.ui.common.RectangularButton
import com.sza.tourist.wear.ui.common.WearFitText
import com.sza.tourist.wear.ui.common.WearScreenScaffold
import com.sza.tourist.wear.ui.common.rememberWearListState
import com.sza.tourist.wear.ui.common.wearBandEdgeOffset
import com.sza.tourist.wear.ui.common.wearMaxSquareSide
import com.sza.tourist.wear.ui.common.wearRingInset
import com.sza.tourist.wear.ui.player.common.rotaryActionSwallow
import java.util.Locale

private val MENU_BUTTON_HEIGHT = 26.dp
private val MENU_BUTTON_TOP_GAP = 2.dp

/** Widest word of the 13 locales with room around it, as a share of the regions' width. */
private const val MENU_BUTTON_WIDTH_FRACTION = 0.5f

/** Room between the menu button's lower corners and the arc of the glass, on each side. */
private val MENU_BUTTON_ARC_CLEARANCE = 4.dp

/**
 * The watch stopwatch: one, two or four independent measurements on one surface.
 *
 * The regions take the largest square the round glass holds whole, and everything that acts on the
 * whole measurement sits behind the single menu control below them - a mis-tap on the main surface must
 * not be able to stop four measurements at once (strategic §5).
 *
 * TOURST-0176: the menu control is narrow and stands as low as the arc admits it. As wide as the regions it
 * could not go below the inscribed square, and the strip under it was height the Lap and Stop buttons lacked.
 *
 * The screen owns no measurement of its own: every button is one call into the view model, which reads
 * the clock at the tap and hands the change to the app-wide stopwatch session (S3555).
 */
@Composable
fun WearStopwatchScreen(
    onLeave: () -> Unit = {},
    viewModel: WearStopwatchViewModel = hiltViewModel()
) {
    val uiState by viewModel.uiState.collectAsStateWithLifecycle()
    var menuOpen by remember { mutableStateOf(false) }
    var resultOpen by remember { mutableStateOf(false) }
    var resultText by remember { mutableStateOf<String?>(null) }
    val menuScrollState = rememberScrollState()
    val resultListState = rememberWearListState()
    val menuButtonWidth = wearMaxSquareSide() * MENU_BUTTON_WIDTH_FRACTION
    // The two words are resolved here, as format strings, and filled in when the result is rendered:
    // the renderer is plain Kotlin and its label lambdas run outside composition, where a resource
    // lookup cannot happen at all.
    val participantFormat = stringResource(R.string.wear_stopwatch_participant)
    val lapFormat = stringResource(R.string.wear_stopwatch_lap_n)
    val labels = remember(participantFormat, lapFormat) {
        WearStopwatchResultLabels(
            participant = { number -> String.format(Locale.getDefault(), participantFormat, number) },
            lap = { number -> String.format(Locale.getDefault(), lapFormat, number) }
        )
    }

    // While a measurement runs the display is what the wearer is watching, so it is held awake; a
    // stopped screen releases the claim and the watch dims on its own schedule.
    KeepScreenOnEffect(enabled = uiState.anyRunning)
    StopwatchSessionEffects(viewModel, uiState.askNotificationPermission)

    // S3362: the result page is a list raised over the stopwatch, and its title reaches the clock, so
    // while it is up the clock scrolls away with it instead of being drawn over the title.
    WearScreenScaffold(
        contentPadding = PaddingValues(0.dp),
        scrollState = if (resultOpen) resultListState else null
    ) {
        Column(
            modifier = Modifier
                .fillMaxSize()
                // Nothing here scrolls, so the crown has no work - but the screen still claims the
                // focus stack, or the turn reaches whichever list was focused before this program
                // opened and scrolls it out of sight behind the stopwatch.
                .rotaryActionSwallow()
                .padding(
                    top = wearRingInset(),
                    bottom = wearBandEdgeOffset(menuButtonWidth + MENU_BUTTON_ARC_CLEARANCE * 2)
                ),
            horizontalAlignment = Alignment.CenterHorizontally
        ) {
            WearStopwatchRegions(
                state = uiState.state,
                nowMillis = uiState.nowMillis,
                onStartOrLap = viewModel::onStartOrLap,
                onStopOrReset = viewModel::onStopOrReset,
                modifier = Modifier
                    .width(wearMaxSquareSide())
                    .weight(1f)
            )
            // Holding the menu control leaves the program, the same gesture the calculator uses - the
            // screen does not own the back stack, so leaving is the host's word, handed in.
            RectangularButton(
                onClick = { menuOpen = true },
                onLongClick = onLeave,
                modifier = Modifier
                    .width(menuButtonWidth)
                    .padding(top = MENU_BUTTON_TOP_GAP)
                    .height(MENU_BUTTON_HEIGHT),
                colors = ButtonDefaults.secondaryButtonColors()
            ) {
                // S3362: the control is 26 dp tall and sized by the glass, so a large system font
                // scale had nowhere to put the extra ink and the word was cut. It shrinks to fit for
                // the same reason the region buttons do (WO-V1).
                WearFitText(
                    text = stringResource(R.string.wear_stopwatch_menu),
                    style = MaterialTheme.typography.button
                )
            }
        }

        if (menuOpen) {
            WearStopwatchMenuSheet(
                participantCount = uiState.participantCount,
                scrollState = menuScrollState,
                actions = stopwatchMenuActions(
                    viewModel = viewModel,
                    onClose = { menuOpen = false },
                    onResult = {
                        // The page is shown the text just rendered rather than the stored one: the
                        // store is written asynchronously and still holds the previous measurement here.
                        val rendered = WearStopwatchResultRenderer.render(uiState.state, uiState.nowMillis, labels)
                        viewModel.onResultRendered(rendered)
                        resultText = rendered
                        menuOpen = false
                        resultOpen = true
                    }
                )
            )
        }

        if (resultOpen) {
            WearStopwatchResultPage(
                text = resultText ?: uiState.lastResult,
                listState = resultListState,
                onDismiss = { resultOpen = false }
            )
        }
    }
}

/**
 * S3555: the repaint runs only while the screen is seen, because the measurement lives on without it; and
 * the notification permission is asked at the start of a measurement, never before it - whatever the
 * answer, it only re-syncs the ongoing-activity indicator.
 */
@Composable
private fun StopwatchSessionEffects(viewModel: WearStopwatchViewModel, askNotificationPermission: Boolean) {
    LifecycleStartEffect(viewModel) {
        viewModel.onScreenVisible(true)
        onStopOrDispose { viewModel.onScreenVisible(false) }
    }
    val permissionLauncher = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) {
        viewModel.onNotificationPermissionResult()
    }
    LaunchedEffect(askNotificationPermission) {
        if (askNotificationPermission) {
            viewModel.onNotificationPermissionAsked()
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                permissionLauncher.launch(Manifest.permission.POST_NOTIFICATIONS)
            }
        }
    }
}

/**
 * Every menu answer closes the menu, so the closing is written once here instead of five times at the
 * call site; the result page is the one answer that also opens something, and it stays with the screen
 * because only the screen can resolve the words it renders.
 */
private fun stopwatchMenuActions(
    viewModel: WearStopwatchViewModel,
    onClose: () -> Unit,
    onResult: () -> Unit
): WearStopwatchMenuActions = WearStopwatchMenuActions(
    onStartAll = {
        viewModel.onStartAll()
        onClose()
    },
    onStopAll = {
        viewModel.onStopAll()
        onClose()
    },
    onResetAll = {
        viewModel.onResetAll()
        onClose()
    },
    onParticipantCountSelected = { count ->
        viewModel.onParticipantCountSelected(count)
        onClose()
    },
    onResult = onResult,
    onDismiss = onClose
)

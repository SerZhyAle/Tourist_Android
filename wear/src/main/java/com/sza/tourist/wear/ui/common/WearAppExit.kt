package com.sza.tourist.wear.ui.common

import android.app.Activity
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.platform.LocalContext
import timber.log.Timber

/**
 * S1975: the home screen's close command, resolved to the host that can actually perform it.
 *
 * finishAndRemoveTask, not finish or finishAffinity: both of those leave the task entry behind, so
 * the next launch returns the screen the user left instead of the home screen - the defect this
 * ticket removes (strategic ADR-1). This module has no playback service to stop first: the stopwatch's
 * ongoing activity is state the stopwatch keeps itself, and it is not a task of this Activity.
 */
@Composable
internal fun rememberCloseAppAction(): () -> Unit {
    val context = LocalContext.current
    return remember(context) {
        {
            val activity = context as? Activity
            if (activity == null) {
                // Having no host to finish is a real state, not a swallowed failure - name it.
                Timber.w("Close app: composition host is not an Activity, nothing to finish")
            } else {
                activity.finishAndRemoveTask()
            }
        }
    }
}

/**
 * S2472: the home screen's minimize command, paired with [rememberCloseAppAction].
 *
 * moveTaskToBack, the same call the host's HOME BackHandler already uses for the same meaning: the
 * app leaves the foreground and nothing else changes. Used while the stopwatch ongoing activity is
 * running and by the home screen's sleep affordance.
 */
@Composable
internal fun rememberMinimizeAppAction(): () -> Unit {
    val context = LocalContext.current
    return remember(context) {
        {
            val activity = context as? Activity
            if (activity == null) {
                Timber.w("Minimize app: composition host is not an Activity, nothing to send back")
            } else {
                activity.moveTaskToBack(true)
            }
        }
    }
}

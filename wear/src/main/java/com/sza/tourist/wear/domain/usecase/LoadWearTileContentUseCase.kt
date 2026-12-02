package com.sza.tourist.wear.domain.usecase

import android.content.Context
import com.sza.tourist.wear.R
import com.sza.tourist.wear.domain.capability.WearRestrictedCapabilities
import com.sza.tourist.wear.domain.catalog.WearAppCatalog
import com.sza.tourist.wear.domain.model.WearDestinationId
import com.sza.tourist.wear.domain.model.WearLaunchTarget
import com.sza.tourist.wear.domain.model.WearTileContent
import com.sza.tourist.wear.domain.model.WearTileKind
import com.sza.tourist.wear.domain.model.WearTileRunningProgram
import com.sza.tourist.wear.domain.model.WearTileShortcut
import com.sza.tourist.wear.domain.model.destinationFor
import com.sza.tourist.wear.domain.repository.WearStopwatchSessionRepository
import dagger.hilt.android.qualifiers.ApplicationContext
import javax.inject.Inject

/**
 * S1955 / S2511: reads the content for a Wear OS tile from local repositories only.
 *
 * Trimmed to the kit: carries only [WearTileKind.PROGRAMS] (FastMediaSorter's resource, stream,
 * favourites and sections tiles belong to sorter surfaces this product does not carry).
 */
class LoadWearTileContentUseCase @Inject constructor(
    @ApplicationContext private val context: Context,
    private val capabilities: WearRestrictedCapabilities,
    private val stopwatchSession: WearStopwatchSessionRepository
) {
    suspend operator fun invoke(kind: WearTileKind): WearTileContent {
        return contentFor(kind)
    }

    private suspend fun contentFor(kind: WearTileKind): WearTileContent = when (kind) {
        WearTileKind.PROGRAMS -> loadProgramsContent()
    }

    /**
     * S2511: the mini-programs, composed from the catalog the Apps screen itself draws.
     *
     * Reading that catalog rather than listing the programs again is what keeps the tile from carrying a
     * second, divergent answer to "which programs exist and in what order".
     *
     * S3555: the stopwatch is the one program that keeps running after its screen is left, and while it
     * does the tile has to say so and lead back to it. The session is read at every draw; the tile is asked
     * to redraw when running starts or stops, so there is nothing to keep in step between those moments.
     */
    private suspend fun loadProgramsContent(): WearTileContent {
        val apps = WearAppCatalog.apps(capabilities)
        val stopwatchRunning = stopwatchSession.current().anyRunning
        return WearTileContent.Shortcuts(
            entries = apps.map { app ->
                WearTileShortcut(
                    destinationId = destinationFor(app.id),
                    contentDescription = context.getString(app.labelRes),
                    launchTarget = WearLaunchTarget.Destination(destinationFor(app.id))
                )
            },
            running = if (stopwatchRunning) runningStopwatch() else null
        )
    }

    private fun runningStopwatch(): WearTileRunningProgram = WearTileRunningProgram(
        destinationId = WearDestinationId.STOPWATCH,
        label = context.getString(R.string.wear_tile_programs_stopwatch_running),
        contentDescription = context.getString(R.string.wear_tile_programs_stopwatch_running_desc)
    )
}

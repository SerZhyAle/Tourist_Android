package com.sza.tourist.wear.domain.usecase

import android.content.Context
import androidx.wear.tiles.TileService
import com.sza.tourist.wear.domain.model.WearTileKind
import com.sza.tourist.wear.tile.WearProgramsTileService
import dagger.hilt.android.qualifiers.ApplicationContext
import javax.inject.Inject

/**
 * S1955 / S2511: requests the Wear OS system to redraw a tile when its content changes.
 *
 * Tile updates are event-driven only - no freshness interval is configured.
 * Trimmed to [WearTileKind.PROGRAMS].
 */
class RequestWearTileRefreshUseCase @Inject constructor(
    @ApplicationContext private val context: Context
) {

    operator fun invoke(kind: WearTileKind) {
        val serviceClass: Class<out TileService> = when (kind) {
            WearTileKind.PROGRAMS -> WearProgramsTileService::class.java
        }
        TileService.getUpdater(context).requestUpdate(serviceClass)
    }
}

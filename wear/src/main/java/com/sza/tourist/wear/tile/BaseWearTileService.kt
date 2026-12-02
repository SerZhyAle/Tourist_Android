package com.sza.tourist.wear.tile

import androidx.concurrent.futures.CallbackToFutureAdapter
import androidx.wear.protolayout.ResourceBuilders
import androidx.wear.protolayout.TimelineBuilders
import androidx.wear.tiles.RequestBuilders
import androidx.wear.tiles.TileBuilders
import androidx.wear.tiles.TileService
import com.google.common.util.concurrent.ListenableFuture
import com.sza.tourist.wear.domain.model.WearTileContent
import com.sza.tourist.wear.domain.model.WearTileKind
import com.sza.tourist.wear.domain.usecase.LoadWearTileContentUseCase
import dagger.Lazy
import dagger.hilt.android.AndroidEntryPoint
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import timber.log.Timber
import javax.inject.Inject

/**
 * S1955 / S2511: Base TileService sharing layout building and content loading logic across Wear OS tiles.
 *
 * Uses [CallbackToFutureAdapter] from `androidx.concurrent:concurrent-futures` instead of Guava's
 * `SettableFuture` so the wear module does not need a direct Guava dependency.
 */
@AndroidEntryPoint
abstract class BaseWearTileService : TileService() {

    // S4941: Lazy and built on IO - the main thread otherwise waits on start-up work building the same graph.
    @Inject
    lateinit var loadWearTileContentUseCase: Lazy<LoadWearTileContentUseCase>

    @Inject
    lateinit var tileLayoutBuilder: Lazy<WearTileLayoutBuilder>

    protected abstract val kind: WearTileKind

    private val serviceScope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)

    @Suppress("TooGenericExceptionCaught")
    override fun onTileRequest(
        requestParams: RequestBuilders.TileRequest
    ): ListenableFuture<TileBuilders.Tile> = CallbackToFutureAdapter.getFuture { completer ->
        val job = serviceScope.launch {
            try {
                val (load, layouts) = withContext(Dispatchers.IO) {
                    loadWearTileContentUseCase.get() to tileLayoutBuilder.get()
                }
                val content = load(kind)
                val layout = layouts.build(content, requestParams.deviceConfiguration)
                val rootElement = layout.root
                if (rootElement == null) {
                    val error = IllegalStateException("Tile $kind has no root layout")
                    Timber.w(error, "Tile %s returned a layout with no root", kind)
                    completer.setException(error)
                    return@launch
                }
                val timeline = TimelineBuilders.Timeline.fromLayoutElement(rootElement)
                val tile = TileBuilders.Tile.Builder()
                    .setResourcesVersion(resourcesVersionOf(content))
                    .setTileTimeline(timeline)
                    .build()
                completer.set(tile)
            } catch (e: CancellationException) {
                completer.setCancelled()
                throw e
            } catch (e: Exception) {
                completer.setException(e)
            }
        }
        completer.addCancellationListener({ job.cancel() }, Runnable::run)
        "WearTileRequest-$kind"
    }

    /**
     * S2511: publishes an image for every glyph the current content draws.
     */
    @Suppress("TooGenericExceptionCaught")
    override fun onTileResourcesRequest(
        requestParams: RequestBuilders.ResourcesRequest
    ): ListenableFuture<ResourceBuilders.Resources> = CallbackToFutureAdapter.getFuture { completer ->
        val job = serviceScope.launch {
            try {
                val load = withContext(Dispatchers.IO) { loadWearTileContentUseCase.get() }
                val drawableIds = drawableIdsOf(load(kind))
                val builder = ResourceBuilders.Resources.Builder()
                    .setVersion(versionOf(drawableIds))
                drawableIds.forEach { drawableId ->
                    builder.addIdToImageMapping(
                        tileImageResourceId(drawableId),
                        ResourceBuilders.ImageResource.Builder()
                            .setAndroidResourceByResId(
                                ResourceBuilders.AndroidImageResourceByResId.Builder()
                                    .setResourceId(drawableId)
                                    .build()
                            )
                            .build()
                    )
                }
                completer.set(builder.build())
            } catch (e: CancellationException) {
                completer.setCancelled()
                throw e
            } catch (e: Exception) {
                completer.setException(e)
            }
        }
        completer.addCancellationListener({ job.cancel() }, Runnable::run)
        "WearTileResources-$kind"
    }

    private fun resourcesVersionOf(content: WearTileContent): String = versionOf(drawableIdsOf(content))

    /** The glyphs [content] needs, in a stable order so the version does not change on re-ordering alone. */
    private fun drawableIdsOf(content: WearTileContent): List<Int> = when (content) {
        // S2511 / S3555: plan at the capacity the layout draws with, which shrinks while a program runs.
        is WearTileContent.Shortcuts ->
            planShortcutGrid(
                content.entries,
                overflow = overflowShortcut(this),
                capacity = shortcutGridCapacity(content)
            )
                .shown
                .map { tileShortcutIconFor(it.destinationId) }
                .distinct()
                .sorted()
    }

    private fun versionOf(drawableIds: List<Int>): String =
        if (drawableIds.isEmpty()) NO_IMAGES_VERSION else drawableIds.joinToString(separator = "-")

    override fun onDestroy() {
        // Releases an in-flight tile request that would otherwise retain this destroyed service.
        serviceScope.cancel()
        super.onDestroy()
    }

    companion object {
        /** Distinct from any id-derived version, which always carries a digit. */
        private const val NO_IMAGES_VERSION = "none"
    }
}

package com.sza.tourist.core

import android.content.Context
import android.content.Intent
import androidx.annotation.ColorRes
import androidx.annotation.DrawableRes
import androidx.annotation.StringRes
import androidx.core.content.pm.ShortcutInfoCompat
import androidx.core.content.pm.ShortcutManagerCompat
import com.sza.tourist.R
import com.sza.tourist.core.di.ApplicationScope
import com.sza.tourist.core.icon.DecoratedShortcutIcons
import com.sza.tourist.ui.flashlight.FrontFlashlightActivity
import com.sza.tourist.ui.flashlight.WaterFlashlightActivity
import com.sza.tourist.ui.sos.SosActivity
import com.sza.tourist.ui.stopwatch.StopwatchActivity
import com.sza.tourist.ui.tourist.counter.TouristCounterActivity
import dagger.hilt.android.qualifiers.ApplicationContext
import kotlinx.coroutines.CoroutineExceptionHandler
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.launch
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import timber.log.Timber
import javax.inject.Inject
import javax.inject.Singleton

/**
 * S1925 (ported in TOURST-0134): the only writer of the dynamic app-icon long-press shortcuts.
 * Publishes the kit's five programs in one ranked call, decorated with FastMediaSorter's program
 * glyphs and day-tone plates.
 */
@Singleton
class AppShortcutsManager @Inject constructor(
    @param:ApplicationContext private val context: Context,
    @param:ApplicationScope private val appScope: CoroutineScope,
) {
    private val publishMutex = Mutex()

    private val refreshFailureHandler = CoroutineExceptionHandler { _, error ->
        Timber.e(error, "App shortcuts: refresh could not read its sources")
    }

    /** Fire-and-forget: callers are launch and locale-change paths that must not wait on shortcut IPC. */
    fun requestRefresh() {
        appScope.launch(refreshFailureHandler) { publishMutex.withLock { publish() } }
    }

    private fun publish() {
        val platformMax = ShortcutManagerCompat.getMaxShortcutCountPerActivity(context)
        val staticCount = ShortcutManagerCompat.getShortcuts(context, ShortcutManagerCompat.FLAG_MATCH_MANIFEST).size
        val slots = DynamicShortcutBudget.dynamicSlots(platformMax, staticCount)
        val candidates = kitDescriptors.map { it.toCandidate(context) }
        val ranked = DynamicShortcutBudget.rankByRecency(candidates, emptyList(), slots) { it.id }
        val shortcuts = ranked.mapIndexed { rank, candidate -> candidate.toShortcut(rank) }
        try {
            ShortcutManagerCompat.setDynamicShortcuts(context, shortcuts)
        } catch (e: IllegalArgumentException) {
            Timber.w(
                e,
                "App shortcuts: platform refused %d dynamic shortcuts (max=%d, static=%d); previous set kept",
                shortcuts.size,
                platformMax,
                staticCount,
            )
        } catch (e: IllegalStateException) {
            Timber.w(e, "App shortcuts: publication rejected while the user is locked or rate-limited")
        }
    }

    private fun ShortcutCandidate.toShortcut(rank: Int): ShortcutInfoCompat =
        ShortcutInfoCompat.Builder(context, id)
            .setShortLabel(label)
            .setLongLabel(label)
            .setIcon(DecoratedShortcutIcons.forGlyph(context, iconRes, hueRes))
            .setIntent(intent)
            .setRank(rank)
            .build()

    internal data class KitShortcutDescriptor(
        val routeKey: String,
        @param:StringRes val labelRes: Int,
        @param:DrawableRes val iconRes: Int,
        @param:ColorRes val hueRes: Int,
        val intentFactory: (Context) -> Intent,
    ) {
        val id: String get() = FEATURE_ID_PREFIX + routeKey

        fun toCandidate(context: Context): ShortcutCandidate {
            val intent = intentFactory(context).apply {
                // A shortcut intent without an action is rejected by ShortcutInfo.Builder.
                if (action == null) action = Intent.ACTION_VIEW
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            return ShortcutCandidate(
                id = id,
                label = context.getString(labelRes),
                iconRes = iconRes,
                hueRes = hueRes,
                intent = intent,
            )
        }
    }

    internal class ShortcutCandidate(
        val id: String,
        val label: String,
        @param:DrawableRes val iconRes: Int,
        @param:ColorRes val hueRes: Int,
        val intent: Intent,
    )

    internal companion object {
        const val FEATURE_ID_PREFIX = "route_"

        val kitDescriptors: List<KitShortcutDescriptor> = listOf(
            KitShortcutDescriptor(
                routeKey = "sos",
                labelRes = R.string.sos_title,
                iconRes = R.drawable.ic_sos,
                hueRes = R.color.color_program_accent_red,
                intentFactory = SosActivity::createIntent,
            ),
            KitShortcutDescriptor(
                routeKey = "water_flashlight",
                labelRes = R.string.water_flashlight_title,
                iconRes = R.drawable.ic_water_flashlight,
                hueRes = R.color.color_program_accent_amber,
                intentFactory = WaterFlashlightActivity::createIntent,
            ),
            KitShortcutDescriptor(
                routeKey = "front_flashlight",
                labelRes = R.string.front_flashlight_title,
                iconRes = R.drawable.ic_front_flashlight,
                hueRes = R.color.color_program_accent_amber,
                intentFactory = FrontFlashlightActivity::createIntent,
            ),
            KitShortcutDescriptor(
                routeKey = "stopwatch",
                labelRes = R.string.stopwatch_title,
                iconRes = R.drawable.ic_stopwatch,
                hueRes = R.color.color_program_accent_orange,
                intentFactory = StopwatchActivity::createIntent,
            ),
            KitShortcutDescriptor(
                routeKey = "counter",
                labelRes = R.string.tourist_tile_counter,
                iconRes = R.drawable.ic_add,
                hueRes = R.color.color_program_accent_green,
                intentFactory = TouristCounterActivity::createIntent,
            ),
        )
    }
}

/** S1925: the pure half of publication - how many places exist and who gets them. */
internal object DynamicShortcutBudget {

    /** The platform counts manifest shortcuts against the same per-activity limit and refuses the whole call. */
    fun dynamicSlots(platformMax: Int, staticCount: Int): Int = (platformMax - staticCount).coerceAtLeast(0)

    /**
     * S5143 (ADR-5): [leading] keeps its order and its places; the rest are ordered by time of use, newest first,
     * and an object two sources both offer keeps only its latest entry.
     */
    fun <T> rankByRecency(leading: List<T>, recents: List<Pair<T, Long>>, slots: Int, idOf: (T) -> String): List<T> {
        val leadingIds = leading.mapTo(mutableSetOf(), idOf)
        val newestFirst = recents
            .sortedByDescending { it.second }
            .map { it.first }
            .filterNot { idOf(it) in leadingIds }
            .distinctBy(idOf)
        return (leading + newestFirst).take(slots)
    }
}

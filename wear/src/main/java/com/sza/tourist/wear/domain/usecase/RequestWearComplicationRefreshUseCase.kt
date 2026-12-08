package com.sza.tourist.wear.domain.usecase

import android.app.PendingIntent
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import androidx.wear.watchface.complications.datasource.ComplicationDataSourceUpdateRequester
import com.sza.tourist.wear.MainActivity
import com.sza.tourist.wear.complication.BaseWearComplicationService
import com.sza.tourist.wear.complication.BaseWearFaceSlotComplicationService
import com.sza.tourist.wear.complication.WearClockStyleComplicationService
import com.sza.tourist.wear.complication.WearFaceSlot1ComplicationService
import com.sza.tourist.wear.complication.WearFaceSlot2ComplicationService
import com.sza.tourist.wear.complication.WearFaceSlot3ComplicationService
import com.sza.tourist.wear.complication.WearFaceSlot4ComplicationService
import com.sza.tourist.wear.complication.WearFaceSlot5ComplicationService
import com.sza.tourist.wear.complication.WearFaceSlot6ComplicationService
import com.sza.tourist.wear.complication.WearScreenOffComplicationService
import com.sza.tourist.wear.complication.WearSosComplicationService
import com.sza.tourist.wear.complication.WearStopwatchComplicationService
import com.sza.tourist.wear.complication.WearTouristComplicationService
import com.sza.tourist.wear.complication.WearWaterFlashlightComplicationService
import com.sza.tourist.wear.domain.model.WearComplicationKind
import dagger.hilt.android.qualifiers.ApplicationContext
import timber.log.Timber
import javax.inject.Inject

/**
 * S2047 / S4939: requests the Wear OS system to update kit launch complications and restores
 * dropped tap PendingIntent records after a process force-stop.
 *
 * TOURST-0133: also names the providers a phone choice reaches - the six face-slot providers (and the
 * screen-off component a face may still be bound to) and the style provider on the face's hidden slot.
 */
class RequestWearComplicationRefreshUseCase @Inject constructor(
    @ApplicationContext private val context: Context
) {

    operator fun invoke(kind: WearComplicationKind) {
        ComplicationDataSourceUpdateRequester
            .create(context, ComponentName(context, serviceClassFor(kind)))
            .requestUpdateAll()
    }

    /**
     * S3707: the watch face's hidden style slot carries the app backdrop, and its provider declares no
     * polling, so a backdrop change on the watch has to ask for the update itself.
     */
    fun refreshWatchFaceStyle() {
        for (service in WATCH_FACE_PROVIDERS) {
            ComplicationDataSourceUpdateRequester
                .create(context, ComponentName(context, service))
                .requestUpdateAll()
        }
    }

    /** S4940 / S3990: updates the hidden style slot when phone battery band changes. */
    fun refreshPhoneBatteryBand() {
        ComplicationDataSourceUpdateRequester
            .create(context, ComponentName(context, WearClockStyleComplicationService::class.java))
            .requestUpdateAll()
    }

    /** S5265: updates only the watch-face slots currently showing the dual battery option. */
    fun refreshFaceSlots(slots: Collection<Int>) {
        for (slot in slots) {
            val provider = FACE_SLOT_PROVIDERS.getOrNull(slot - 1) ?: continue
            ComplicationDataSourceUpdateRequester
                .create(context, ComponentName(context, provider))
                .requestUpdateAll()
        }
    }

    /**
     * S4939: a tap action is a PendingIntent record the system can drop (a force-stop is the documented
     * case) while the face keeps the data it was handed. A provider with no update period is never asked
     * again, so its button stays dead unless the app asks. A live record is left alone.
     */
    fun restoreDroppedTapActions() {
        for (kind in WearComplicationKind.entries) {
            val requestCode = BaseWearComplicationService.REQUEST_CODE_BASE + kind.ordinal
            val alive = hasTapRecord(requestCode)
            Timber.d("Complication tap record check: %s alive=%s", kind.name, alive)
            if (!alive) {
                invoke(kind)
            }
        }
        // S4944: the face-slot providers and the screen-off one. A slot whose choice has no tap (a battery
        // value, an empty zone) never holds a record, so this asks for an update that answers the same.
        for ((provider, requestCode) in FACE_SLOT_TAP_PROVIDERS) {
            if (!hasTapRecord(requestCode)) {
                ComplicationDataSourceUpdateRequester
                    .create(context, ComponentName(context, provider))
                    .requestUpdateAll()
            }
        }
    }

    private fun serviceClassFor(kind: WearComplicationKind): Class<out BaseWearComplicationService> =
        when (kind) {
            WearComplicationKind.TOURIST -> WearTouristComplicationService::class.java
            WearComplicationKind.WATER_FLASHLIGHT -> WearWaterFlashlightComplicationService::class.java
            WearComplicationKind.SOS -> WearSosComplicationService::class.java
            WearComplicationKind.STOPWATCH -> WearStopwatchComplicationService::class.java
        }

    // Extras are not part of a PendingIntent's identity, so the bare activity intent matches the provider's.
    private fun hasTapRecord(requestCode: Int): Boolean = PendingIntent.getActivity(
        context,
        requestCode,
        Intent(context, MainActivity::class.java),
        PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE
    ) != null

    companion object {
        /** The six watch-face button slot providers, in 1-based wire slot order. */
        val FACE_SLOT_PROVIDERS: List<Class<*>> = listOf(
            WearFaceSlot1ComplicationService::class.java,
            WearFaceSlot2ComplicationService::class.java,
            WearFaceSlot3ComplicationService::class.java,
            WearFaceSlot4ComplicationService::class.java,
            WearFaceSlot5ComplicationService::class.java,
            WearFaceSlot6ComplicationService::class.java
        )

        /**
         * Every component a face button can be bound to: a face whose top-right zone was bound to the
         * Screen off provider stays bound to it, and it serves the same slot-6 choice.
         */
        val FACE_SLOT_BOUND_PROVIDERS: List<Class<*>> =
            FACE_SLOT_PROVIDERS + WearScreenOffComplicationService::class.java

        /** The face-slot providers and the screen-off one, each with the request code of its tap record. */
        private val FACE_SLOT_TAP_PROVIDERS: List<Pair<Class<*>, Int>> = listOf(
            WearScreenOffComplicationService::class.java to WearScreenOffComplicationService.REQUEST_CODE
        ) + FACE_SLOT_PROVIDERS.mapIndexed { index, provider ->
            provider to (BaseWearFaceSlotComplicationService.REQUEST_CODE_BASE + index + 1)
        }

        /** The providers bound to the watch face's hidden slots, which follow the backdrop together. */
        val WATCH_FACE_PROVIDERS: List<Class<*>> = listOf(
            WearClockStyleComplicationService::class.java
        )
    }
}

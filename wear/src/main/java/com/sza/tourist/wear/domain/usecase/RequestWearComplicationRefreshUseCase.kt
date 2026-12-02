package com.sza.tourist.wear.domain.usecase

import android.app.PendingIntent
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import androidx.wear.watchface.complications.datasource.ComplicationDataSourceUpdateRequester
import com.sza.tourist.wear.MainActivity
import com.sza.tourist.wear.complication.BaseWearComplicationService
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
}

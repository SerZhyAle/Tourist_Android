package com.sza.tourist.wear.complication

import android.app.PendingIntent
import android.content.Intent
import android.graphics.drawable.Icon
import androidx.annotation.DrawableRes
import androidx.annotation.StringRes
import androidx.wear.watchface.complications.data.ComplicationData
import androidx.wear.watchface.complications.data.ComplicationType
import androidx.wear.watchface.complications.data.MonochromaticImage
import androidx.wear.watchface.complications.data.NoDataComplicationData
import androidx.wear.watchface.complications.data.PlainComplicationText
import androidx.wear.watchface.complications.data.ShortTextComplicationData
import androidx.wear.watchface.complications.datasource.ComplicationRequest
import androidx.wear.watchface.complications.datasource.SuspendingComplicationDataSourceService
import com.sza.tourist.wear.MainActivity
import com.sza.tourist.wear.R
import com.sza.tourist.wear.data.wear.WatchBatteryReportSender
import com.sza.tourist.wear.domain.capability.WearRestrictedCapabilities
import com.sza.tourist.wear.domain.capability.offersTouristProgram
import com.sza.tourist.wear.domain.model.WearDestinationId
import com.sza.tourist.wear.domain.model.WearFaceSlots
import com.sza.tourist.wear.domain.model.WearFaceSystemItem
import com.sza.tourist.wear.domain.model.WearLaunchTarget
import com.sza.tourist.wear.domain.model.markWearScreenOffRequest
import com.sza.tourist.wear.domain.model.writeTo
import com.sza.tourist.wear.domain.repository.WearFaceSlotsRepository
import com.sza.tourist.wear.domain.repository.WearPhoneBatteryRepository
import com.sza.tourist.wear.util.rethrowIfCancellation
import dagger.Lazy
import dagger.hilt.android.AndroidEntryPoint
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.withContext
import timber.log.Timber
import javax.inject.Inject

/**
 * S3558: serves one watch-face slot the choice the phone made for it.
 *
 * One subclass per slot (ADR-2): a request does not say which slot asks, and a face without code can
 * only name a provider by its component. Always SHORT_TEXT (ADR-3) - the face fixes the requested type,
 * and a short text carries both the glyph and the value.
 *
 * Nothing to draw answers [NoDataComplicationData] without a placeholder, never null and never
 * EmptyComplicationData: null means "no update" and would leave the previous choice on the face, and
 * the library refuses EMPTY from a data source with an exception that kills the process.
 *
 * Trimmed to the kit (TOURST-0133): the choices are a kit program shortcut, a system value or screen,
 * screen off, or nothing. FastMediaSorter's content items (favourites, last resource, now playing) belong
 * to a media library this product does not have.
 */
@AndroidEntryPoint
abstract class BaseWearFaceSlotComplicationService : SuspendingComplicationDataSourceService() {

    // S4941: Lazy and built on IO - the main thread otherwise waits on start-up work building the same graph.
    @Inject
    lateinit var faceSlotsRepository: Lazy<WearFaceSlotsRepository>

    @Inject
    lateinit var systemReader: Lazy<WearFaceSlotSystemReader>

    @Inject
    lateinit var capabilities: WearRestrictedCapabilities

    @Inject
    lateinit var phoneBatteryRepository: Lazy<WearPhoneBatteryRepository>

    @Inject
    lateinit var watchBatteryReportSender: Lazy<WatchBatteryReportSender>

    @Inject
    lateinit var hikingBuilder: Lazy<WearHikingComplicationDataBuilder>

    /** 1-based, as the wire keys are. */
    protected abstract val slot: Int

    /** Each component keeps its own tap record, which the start-up tap-record check looks up by this code. */
    protected open val tapRequestCode: Int
        get() = REQUEST_CODE_BASE + slot

    override suspend fun onComplicationRequest(request: ComplicationRequest): ComplicationData {
        if (request.complicationType != ComplicationType.SHORT_TEXT) return NoDataComplicationData()
        return slotShortText()
    }

    /** The slot's current choice as short text, or no data when that choice draws nothing. */
    protected suspend fun slotShortText(): ComplicationData {
        val repository = withContext(Dispatchers.IO) {
            Timber.d("S4941: face slot $slot built on ${Thread.currentThread().name}")
            faceSlotsRepository.get()
        }
        val option = repository.slots.first().optionFor(slot)
        return when (val plan = WearFaceSlotContentResolver.planFor(option)) {
            WearFaceSlotPlan.Blank -> NoDataComplicationData()
            is WearFaceSlotPlan.Shortcut -> shortcutData(plan)
            is WearFaceSlotPlan.System -> systemData(plan)
            is WearFaceSlotPlan.ScreenOff -> screenOffData(plan)
            is WearFaceSlotPlan.Battery -> batteryData(plan)
            WearFaceSlotPlan.Date -> dateData()
            is WearFaceSlotPlan.Hiking -> if (capabilities.offersTouristProgram()) {
                withContext(Dispatchers.IO) { hikingBuilder.get() }.build(plan.reading, tapRequestCode)
            } else {
                NoDataComplicationData()
            }
        }
    }

    override fun getPreviewData(type: ComplicationType): ComplicationData? {
        if (type != ComplicationType.SHORT_TEXT) return null
        val plan = WearFaceSlotContentResolver.planFor(WearFaceSlots.DEFAULT.optionFor(slot))
        val icon: Int? = when (plan) {
            WearFaceSlotPlan.Blank -> R.drawable.ic_open_in_new
            is WearFaceSlotPlan.Shortcut -> plan.icon
            is WearFaceSlotPlan.System -> plan.icon
            is WearFaceSlotPlan.ScreenOff -> plan.icon
            is WearFaceSlotPlan.Battery -> plan.icon
            WearFaceSlotPlan.Date -> null
            is WearFaceSlotPlan.Hiking -> WearHikingReadingFormatter.iconOf(plan.reading)
        }
        return shortText(PREVIEW_TEXT, getString(R.string.app_name), icon, tapIntent = null)
    }

    private fun screenOffData(plan: WearFaceSlotPlan.ScreenOff): ComplicationData {
        val tap = pendingActivity(Intent(this, MainActivity::class.java).markWearScreenOffRequest())
        return shortText(
            text = "",
            description = getString(R.string.wear_screen_off),
            icon = plan.icon,
            tapIntent = tap
        )
    }

    private fun shortcutData(plan: WearFaceSlotPlan.Shortcut): ComplicationData {
        val label = WearFaceSlotContentResolver.labelResFor(plan.destination, capabilities) ?: R.string.app_name
        // The glyph alone is the button: an empty text is accepted by the library (it builds its own
        // ComplicationText.EMPTY the same way) and the face draws nothing beside the icon.
        val tap = appTapIntent(WearLaunchTarget.Destination(plan.destination))
        return shortText(text = "", description = getString(label), icon = plan.icon, tapIntent = tap)
    }

    private suspend fun batteryData(plan: WearFaceSlotPlan.Battery): ComplicationData {
        val (watchText, phoneReport) = withContext(Dispatchers.IO) {
            val watchValue = systemReader.get().valueText(WearFaceSystemItem.BATTERY)
            val phone = phoneBatteryRepository.get().report.first()
            watchValue?.removeSuffix("%")?.toIntOrNull()?.let { percent ->
                runCatching { watchBatteryReportSender.get().pushIfDue(percent) }
                    .onFailure { it.rethrowIfCancellation() }
            }
            watchValue to phone
        }
        if (watchText == null) return NoDataComplicationData()
        val nowMs = System.currentTimeMillis()
        val freshPhone = phoneReport?.takeIf {
            nowMs - it.timestampMs in 0..WearPhoneBatteryRepository.STALE_AFTER_MS
        }
        val phoneText = freshPhone?.let { "${it.percent}%" }
            ?: getString(R.string.wear_battery_slot_phone_unknown)
        val description = getString(
            R.string.wear_complication_face_slot_battery_dual_a11y,
            watchText,
            phoneText
        )
        val tap = appTapIntent(WearLaunchTarget.Destination(WearDestinationId.BATTERY_STATUS))
        return shortText(
            text = watchText,
            description = description,
            icon = plan.icon,
            tapIntent = tap,
            title = phoneText
        )
    }

    private suspend fun dateData(): ComplicationData {
        // Off the main thread: the calendar handler lookup is a package-manager IPC.
        val (handler, value) = withContext(Dispatchers.IO) {
            val reader = systemReader.get()
            reader.calendarHandlerIntentFor() to reader.valueText(WearFaceSystemItem.DATE)
        }
        if (value == null) return NoDataComplicationData()
        val label = getString(R.string.wear_complication_face_slot_date)
        val description = getString(R.string.wear_complication_face_slot_value_a11y, label, value)
        return shortText(value, description, icon = null, handler?.let(::pendingActivity))
    }

    private suspend fun systemData(plan: WearFaceSlotPlan.System): ComplicationData {
        // Off the main thread: the handler lookup is a package-manager IPC.
        val (handler, value) = withContext(Dispatchers.IO) {
            val reader = systemReader.get()
            plan.tapAction?.let(reader::handlerIntentFor) to reader.valueText(plan.item)
        }
        return if ((plan.needsHandler && handler == null) || value == null) {
            NoDataComplicationData()
        } else {
            val label = getString(systemLabelFor(plan.item))
            val description = if (value.isEmpty()) {
                label
            } else {
                getString(R.string.wear_complication_face_slot_value_a11y, label, value)
            }
            shortText(value, description, plan.icon, handler?.let(::pendingActivity))
        }
    }

    private fun shortText(
        text: String,
        description: String,
        @DrawableRes icon: Int?,
        tapIntent: PendingIntent?,
        title: String? = null
    ): ComplicationData {
        val builder = ShortTextComplicationData.Builder(
            text = PlainComplicationText.Builder(text).build(),
            contentDescription = PlainComplicationText.Builder(description).build()
        )
        // A null icon leaves the slot text-only, the shape the date slot ships (S5266).
        if (icon != null) {
            val image = Icon.createWithResource(this, icon)
            builder.setMonochromaticImage(MonochromaticImage.Builder(image).setAmbientImage(image).build())
        }
        if (title != null) {
            builder.setTitle(PlainComplicationText.Builder(title).build())
        }
        if (tapIntent != null) {
            builder.setTapAction(tapIntent)
        }
        return builder.build()
    }

    private fun appTapIntent(target: WearLaunchTarget): PendingIntent {
        val intent = Intent(this, MainActivity::class.java).apply { target.writeTo(this) }
        return pendingActivity(intent)
    }

    // Extras do not count toward PendingIntent identity, so every slot needs its own request code or the
    // six slots opening MainActivity would overwrite one another's target; offset past the 0..3 the
    // stand-alone kit program providers use.
    private fun pendingActivity(intent: Intent): PendingIntent = PendingIntent.getActivity(
        this,
        tapRequestCode,
        intent,
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
    )

    @StringRes
    private fun systemLabelFor(item: WearFaceSystemItem): Int = when (item) {
        WearFaceSystemItem.BATTERY -> R.string.wear_complication_face_slot_battery
        WearFaceSystemItem.DATE -> R.string.wear_complication_face_slot_date
        WearFaceSystemItem.NEXT_ALARM -> R.string.wear_complication_face_slot_next_alarm
        WearFaceSystemItem.ALARMS -> R.string.wear_complication_face_slot_alarms
        WearFaceSystemItem.TIMER -> R.string.wear_complication_face_slot_timer
        WearFaceSystemItem.SCREEN_OFF -> R.string.wear_screen_off
    }

    internal companion object {
        const val PREVIEW_TEXT = "Tourist"
        const val REQUEST_CODE_BASE = 3558_00
    }
}

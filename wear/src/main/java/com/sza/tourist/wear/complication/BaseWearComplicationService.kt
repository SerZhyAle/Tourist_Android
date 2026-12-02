package com.sza.tourist.wear.complication

import android.app.PendingIntent
import android.content.Intent
import android.graphics.drawable.Icon
import androidx.wear.watchface.complications.data.ComplicationData
import androidx.wear.watchface.complications.data.ComplicationType
import androidx.wear.watchface.complications.data.LongTextComplicationData
import androidx.wear.watchface.complications.data.MonochromaticImage
import androidx.wear.watchface.complications.data.MonochromaticImageComplicationData
import androidx.wear.watchface.complications.data.NoDataComplicationData
import androidx.wear.watchface.complications.data.PlainComplicationText
import androidx.wear.watchface.complications.data.ShortTextComplicationData
import androidx.wear.watchface.complications.datasource.ComplicationRequest
import androidx.wear.watchface.complications.datasource.SuspendingComplicationDataSourceService
import com.sza.tourist.wear.MainActivity
import com.sza.tourist.wear.domain.model.WearComplicationContent
import com.sza.tourist.wear.domain.model.WearComplicationKind
import com.sza.tourist.wear.domain.model.WearLaunchTarget
import com.sza.tourist.wear.domain.model.writeTo
import com.sza.tourist.wear.domain.usecase.LoadWearComplicationContentUseCase
import com.sza.tourist.wear.ui.apps.WearAppIconCatalog
import dagger.Lazy
import dagger.hilt.android.AndroidEntryPoint
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import javax.inject.Inject

/**
 * S2047 / S3404 / S4081: abstract base service for Wear OS kit launch complication data sources.
 *
 * Supports SHORT_TEXT, LONG_TEXT and MONOCHROMATIC_IMAGE (registered via legacy `ICON` metadata tag
 * per S4081) so every slot on Tourist Watch Face can bind any kit program from the system picker.
 */
@AndroidEntryPoint
abstract class BaseWearComplicationService : SuspendingComplicationDataSourceService() {

    @Inject
    lateinit var loadContent: Lazy<LoadWearComplicationContentUseCase>

    protected abstract val kind: WearComplicationKind

    override suspend fun onComplicationRequest(request: ComplicationRequest): ComplicationData? {
        // S4941: built off the main thread, which otherwise waits on start-up work building the same graph.
        val load = withContext(Dispatchers.IO) {
            loadContent.get()
        }
        val text = WearComplicationTextFormatter(resources).format(load(kind))
            ?: return NoDataComplicationData()
        return mapTextToData(request.complicationType, text)
    }

    override fun getPreviewData(type: ComplicationType): ComplicationData? {
        val sample = WearComplicationTextFormatter(resources).format(
            WearComplicationContent.ProgramLaunch(
                kind = kind,
                launchTarget = WearLaunchTarget.Destination(kind.destinationId)
            )
        )?.copy(launchTarget = null) ?: return null
        return mapTextToData(type, sample)
    }

    private fun mapTextToData(type: ComplicationType, value: WearComplicationText): ComplicationData? {
        val tapIntent = createTapPendingIntent(value.launchTarget)

        return when (type) {
            ComplicationType.SHORT_TEXT -> buildShortText(value, tapIntent)
            ComplicationType.LONG_TEXT -> buildLongText(value, tapIntent)
            ComplicationType.MONOCHROMATIC_IMAGE -> buildMonochromaticImage(value, tapIntent)
            else -> null
        }
    }

    private fun buildShortText(
        value: WearComplicationText,
        tapIntent: PendingIntent?
    ): ShortTextComplicationData {
        val builder = ShortTextComplicationData.Builder(
            text = PlainComplicationText.Builder(value.shortText).build(),
            contentDescription = PlainComplicationText.Builder(value.contentDescription).build()
        ).setMonochromaticImage(createMonochromaticImage())

        if (tapIntent != null) {
            builder.setTapAction(tapIntent)
        }
        return builder.build()
    }

    private fun buildLongText(
        value: WearComplicationText,
        tapIntent: PendingIntent?
    ): LongTextComplicationData {
        val builder = LongTextComplicationData.Builder(
            text = PlainComplicationText.Builder(value.longText).build(),
            contentDescription = PlainComplicationText.Builder(value.contentDescription).build()
        ).setMonochromaticImage(createMonochromaticImage())

        if (tapIntent != null) {
            builder.setTapAction(tapIntent)
        }
        return builder.build()
    }

    private fun buildMonochromaticImage(
        value: WearComplicationText,
        tapIntent: PendingIntent?
    ): MonochromaticImageComplicationData {
        val builder = MonochromaticImageComplicationData.Builder(
            monochromaticImage = createMonochromaticImage(),
            contentDescription = PlainComplicationText.Builder(value.contentDescription).build()
        )
        if (tapIntent != null) {
            builder.setTapAction(tapIntent)
        }
        return builder.build()
    }

    private fun createMonochromaticImage(): MonochromaticImage {
        val icon = Icon.createWithResource(this, WearAppIconCatalog.iconFor(kind.appId))
        return MonochromaticImage.Builder(icon)
            .setAmbientImage(icon)
            .build()
    }

    private fun createTapPendingIntent(target: WearLaunchTarget?): PendingIntent? {
        if (target == null) return null
        val intent = Intent(this, MainActivity::class.java).apply {
            target.writeTo(this)
        }
        return PendingIntent.getActivity(
            this,
            REQUEST_CODE_BASE + kind.ordinal,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
    }

    internal companion object {
        const val REQUEST_CODE_BASE = 2047_00
    }
}

package com.sza.tourist.wear.ui.brand

import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.core.content.ContextCompat
import androidx.core.graphics.drawable.toBitmap
import androidx.wear.compose.material.MaterialTheme
import androidx.wear.compose.material.Text
import com.sza.tourist.wear.R
import com.sza.tourist.wear.ui.player.common.rotaryActionSwallow
import kotlinx.coroutines.delay

/**
 * S1981: how long the frame holds itself, in ms.
 *
 * S3228: reduced from 700ms to 300ms to accelerate wear app startup.
 */
private const val BRAND_FRAME_DURATION_MS = 300L
private val LOGO_SIZE = 72.dp
private val LOGO_WORDMARK_GAP = 16.dp

/**
 * S1981: the branded first frame - shown once per cold start, before the onboarding/navigation
 * branch in `WearApp`, carrying the real product wordmark the system splash cannot render (its icon
 * slot only accepts a picture, never real text - strategic 4/5 ADR-2).
 *
 * S3228: displays the app slogan (`wear_brand_slogan`), with a shortened duration for faster startup.
 *
 * Self-dismissing: no interaction is expected, [onTimeout] fires once after
 * [BRAND_FRAME_DURATION_MS] and the caller is responsible for not recomposing this screen again
 * within the same `Activity` instance (strategic 6 item 4).
 */
@Composable
fun BrandFrameScreen(onTimeout: () -> Unit) {
    LaunchedEffect(Unit) {
        delay(BRAND_FRAME_DURATION_MS)
        onTimeout()
    }

    Box(
        modifier = Modifier
            .fillMaxSize()
            .background(Color.Black)
            .rotaryActionSwallow(),
        contentAlignment = Alignment.Center
    ) {
        Column(
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(LOGO_WORDMARK_GAP)
        ) {
            LauncherIconImage(size = LOGO_SIZE)
            Text(
                text = stringResource(R.string.wear_brand_wordmark),
                style = MaterialTheme.typography.title1,
                textAlign = TextAlign.Center,
                modifier = Modifier.padding(horizontal = LOGO_WORDMARK_GAP)
            )
            Text(
                text = stringResource(R.string.wear_brand_slogan),
                style = MaterialTheme.typography.title3,
                textAlign = TextAlign.Center,
                modifier = Modifier.padding(horizontal = LOGO_WORDMARK_GAP)
            )
        }
    }
}

/**
 * Renders the adaptive launcher icon (`R.mipmap.ic_launcher`) through [ContextCompat.getDrawable]
 * and [toBitmap], avoiding a Coil dependency while preserving the platform-masked adaptive icon.
 */
@Composable
internal fun LauncherIconImage(size: Dp, modifier: Modifier = Modifier) {
    val context = LocalContext.current
    val sizePx = with(LocalDensity.current) { size.roundToPx().coerceAtLeast(1) }
    val bitmap = remember(context, sizePx) {
        ContextCompat.getDrawable(context, R.mipmap.ic_launcher)
            ?.toBitmap(sizePx, sizePx)
            ?.asImageBitmap()
    }
    if (bitmap != null) {
        Image(
            bitmap = bitmap,
            contentDescription = null,
            modifier = modifier.size(size)
        )
    }
}

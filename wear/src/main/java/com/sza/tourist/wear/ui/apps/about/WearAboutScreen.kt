package com.sza.tourist.wear.ui.apps.about

import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.style.Hyphens
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.wear.compose.material.LocalTextStyle
import androidx.wear.compose.material.MaterialTheme
import androidx.wear.compose.material.PositionIndicator
import androidx.wear.compose.material.Text
import com.sza.tourist.wear.BuildConfig
import com.sza.tourist.wear.R
import com.sza.tourist.wear.domain.model.WearAboutLinks
import com.sza.tourist.wear.ui.common.StandardWearCard
import com.sza.tourist.wear.ui.common.WearCaptionText
import com.sza.tourist.wear.ui.common.WearCardDefaultPadding
import com.sza.tourist.wear.ui.common.WearListColumn
import com.sza.tourist.wear.ui.common.WearScreenScaffold
import com.sza.tourist.wear.ui.common.rememberWearListState
import com.sza.tourist.wear.ui.common.wearIsCompactScreen
import com.sza.tourist.wear.ui.settings.SettingsRoutes
import java.util.Locale

private val TITLE_VERTICAL_PADDING = 16.dp
private val LINE_GAP = 4.dp
private const val HEADING_MAX_LINES = 2
private val COMPACT_CARD_PADDING = PaddingValues(horizontal = 6.dp, vertical = 8.dp)

/**
 * ABOUT-PAGE 1.1 rules 1 to 7 on Wear OS (TOURST-0114, TOURST-0115, TOURST-0131).
 *
 * Opened from Settings ([SettingsRoutes.ABOUT]). Shows the product description,
 * the running build version (`BuildConfig.VERSION_NAME` and `BuildConfig.VERSION_CODE`), the author
 * block (`Serhii Zhyhunenko` in Latin in every language and `https://sza.od.ua`), the official site
 * and online guide addresses, and companion mentions with addresses for the parent phone app and
 * the standalone watch face. Contacts nothing on open (rule 4).
 */
@Composable
fun WearAboutScreen() {
    val context = LocalContext.current
    val configuration = LocalConfiguration.current
    val languageTag = configuration.locales[0]?.language ?: Locale.getDefault().language
    val installedFromPlay = remember(context) { WearAboutLinks.isInstalledFromGooglePlay(context) }
    val listState = rememberWearListState(positionKey = SettingsRoutes.ABOUT)

    val productSiteUrl = WearAboutLinks.productSiteUrl(languageTag)
    val guideUrl = WearAboutLinks.guideUrl(languageTag)
    val phoneAppUrl = WearAboutLinks.phoneAppAboutUrl(installedFromPlay, languageTag)
    val watchFaceUrl = WearAboutLinks.watchFaceAboutUrl(installedFromPlay, languageTag)

    WearScreenScaffold(
        contentPadding = PaddingValues(0.dp),
        scrollState = listState,
        positionIndicator = { PositionIndicator(listState) }
    ) {
        WearListColumn(
            modifier = Modifier.fillMaxSize(),
            state = listState
        ) {
            item {
                Text(
                    text = stringResource(R.string.wear_about_title),
                    style = MaterialTheme.typography.title2,
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(vertical = TITLE_VERTICAL_PADDING),
                    textAlign = TextAlign.Center
                )
            }

            item {
                AboutInfoCard(
                    heading = stringResource(R.string.app_name),
                    body = stringResource(R.string.wear_about_description),
                    detail = stringResource(
                        R.string.wear_about_version,
                        BuildConfig.VERSION_NAME,
                        BuildConfig.VERSION_CODE
                    )
                )
            }

            item {
                AboutInfoCard(
                    heading = stringResource(R.string.wear_about_author, WearAboutLinks.AUTHOR_NAME),
                    body = WearAboutLinks.AUTHOR_SITE_URL
                )
            }

            item {
                AboutInfoCard(
                    heading = stringResource(R.string.wear_about_official_site),
                    body = productSiteUrl,
                    detail = stringResource(R.string.wear_about_help) + "\n" + guideUrl
                )
            }

            item {
                AboutInfoCard(
                    heading = stringResource(R.string.wear_about_phone_app_title),
                    body = stringResource(R.string.wear_about_phone_app_mention),
                    detail = phoneAppUrl
                )
            }

            item {
                AboutInfoCard(
                    heading = stringResource(R.string.wear_about_watch_face_title),
                    body = stringResource(R.string.wear_about_watch_face_mention),
                    detail = watchFaceUrl
                )
            }
        }
    }
}

@Composable
private fun AboutInfoCard(
    heading: String,
    body: String,
    detail: String? = null
) {
    val cardPadding = if (wearIsCompactScreen()) COMPACT_CARD_PADDING else WearCardDefaultPadding
    val bodyStyle = MaterialTheme.typography.caption2.copy(hyphens = Hyphens.Auto)
    StandardWearCard(
        contentPadding = cardPadding,
        title = {
            CompositionLocalProvider(LocalTextStyle provides MaterialTheme.typography.caption1) {
                WearCaptionText(
                    text = heading,
                    maxLines = HEADING_MAX_LINES,
                    color = MaterialTheme.colors.onSurface,
                    hyphenateAtFloor = true
                )
            }
        }
    ) {
        Text(
            text = body,
            style = bodyStyle,
            color = MaterialTheme.colors.onSurfaceVariant
        )
        if (detail != null) {
            Spacer(modifier = Modifier.height(LINE_GAP))
            Text(
                text = detail,
                style = bodyStyle,
                color = MaterialTheme.colors.onSurfaceVariant
            )
        }
    }
}

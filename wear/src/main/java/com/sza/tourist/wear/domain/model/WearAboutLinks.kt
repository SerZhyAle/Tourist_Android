package com.sza.tourist.wear.domain.model

import android.content.Context
import android.os.Build
import java.util.Locale

/**
 * ABOUT-PAGE 1.1 rules 3, 6 and 7 (TOURST-0114, TOURST-0115):
 * watch-side author identity, official site and online guide URLs, and companion addresses for the
 * parent phone app (`com.sza.tourist`) and the standalone watch face (`com.sza.tourist.watchface`).
 */
object WearAboutLinks {

    const val AUTHOR_NAME = "Serhii Zhyhunenko"

    const val AUTHOR_SITE_URL = "https://sza.od.ua"

    const val GOOGLE_PLAY_INSTALLER = "com.android.vending"

    const val PHONE_PACKAGE_ID = "com.sza.tourist"

    const val PHONE_PLAY_WEB_URL = "https://play.google.com/store/apps/details?id=$PHONE_PACKAGE_ID"

    const val PRODUCT_SITE_EN = "https://serzhyale.github.io/Tourist_Android/"
    const val PRODUCT_SITE_RU = "https://serzhyale.github.io/Tourist_Android/ru/"
    const val PRODUCT_SITE_UK = "https://serzhyale.github.io/Tourist_Android/uk/"

    const val GUIDE_EN = "https://serzhyale.github.io/Tourist_Android/guide.html"
    const val GUIDE_RU = "https://serzhyale.github.io/Tourist_Android/ru/guide.html"
    const val GUIDE_UK = "https://serzhyale.github.io/Tourist_Android/uk/guide.html"

    const val WATCH_SECTION_ANCHOR = "#watch"

    fun productSiteUrl(languageTag: String): String = when (normalizeLanguage(languageTag)) {
        "ru" -> PRODUCT_SITE_RU
        "uk" -> PRODUCT_SITE_UK
        else -> PRODUCT_SITE_EN
    }

    fun guideUrl(languageTag: String): String = when (normalizeLanguage(languageTag)) {
        "ru" -> GUIDE_RU
        "uk" -> GUIDE_UK
        else -> GUIDE_EN
    }

    fun watchGuideUrl(languageTag: String): String = guideUrl(languageTag) + WATCH_SECTION_ANCHOR

    fun isGooglePlayInstaller(installerPackageName: String?): Boolean =
        installerPackageName == GOOGLE_PLAY_INSTALLER

    fun phoneAppAboutUrl(installedFromPlay: Boolean, languageTag: String): String =
        if (installedFromPlay) PHONE_PLAY_WEB_URL else productSiteUrl(languageTag)

    fun watchFaceAboutUrl(installedFromPlay: Boolean, languageTag: String): String =
        if (installedFromPlay) WearFaceLinks.WEB_URL else watchGuideUrl(languageTag)

    fun isInstalledFromGooglePlay(context: Context): Boolean {
        val installer = runCatching {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                context.packageManager.getInstallSourceInfo(context.packageName).installingPackageName
            } else {
                @Suppress("DEPRECATION")
                context.packageManager.getInstallerPackageName(context.packageName)
            }
        }.getOrNull()
        return isGooglePlayInstaller(installer)
    }

    private fun normalizeLanguage(languageTag: String): String =
        languageTag.trim().lowercase(Locale.ROOT).substringBefore('-').substringBefore('_')
}

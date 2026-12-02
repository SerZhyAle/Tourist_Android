package com.sza.tourist.wear.domain.model

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class WearAboutLinksTest {

    @Test
    fun `author constants follow ABOUT-PAGE rule 3`() {
        assertEquals("Serhii Zhyhunenko", WearAboutLinks.AUTHOR_NAME)
        assertEquals("https://sza.od.ua", WearAboutLinks.AUTHOR_SITE_URL)
    }

    @Test
    fun `site and guide URLs resolve by locale`() {
        assertEquals("https://serzhyale.github.io/Tourist_Android/", WearAboutLinks.productSiteUrl("en"))
        assertEquals("https://serzhyale.github.io/Tourist_Android/ru/", WearAboutLinks.productSiteUrl("ru"))
        assertEquals("https://serzhyale.github.io/Tourist_Android/uk/", WearAboutLinks.productSiteUrl("uk"))

        assertEquals("https://serzhyale.github.io/Tourist_Android/guide.html", WearAboutLinks.guideUrl("en"))
        assertEquals("https://serzhyale.github.io/Tourist_Android/ru/guide.html", WearAboutLinks.guideUrl("ru"))
        assertEquals("https://serzhyale.github.io/Tourist_Android/uk/guide.html", WearAboutLinks.guideUrl("uk"))
    }

    @Test
    fun `companion addresses choose Google Play for Play installs and live site otherwise`() {
        assertTrue(WearAboutLinks.isGooglePlayInstaller("com.android.vending"))
        assertFalse(WearAboutLinks.isGooglePlayInstaller(null))

        assertEquals(
            "https://play.google.com/store/apps/details?id=com.sza.tourist",
            WearAboutLinks.phoneAppAboutUrl(installedFromPlay = true, languageTag = "ru")
        )
        assertEquals(
            "https://serzhyale.github.io/Tourist_Android/ru/",
            WearAboutLinks.phoneAppAboutUrl(installedFromPlay = false, languageTag = "ru")
        )

        assertEquals(
            WearFaceLinks.WEB_URL,
            WearAboutLinks.watchFaceAboutUrl(installedFromPlay = true, languageTag = "uk")
        )
        assertEquals(
            "https://serzhyale.github.io/Tourist_Android/uk/guide.html#watch",
            WearAboutLinks.watchFaceAboutUrl(installedFromPlay = false, languageTag = "uk")
        )
    }
}

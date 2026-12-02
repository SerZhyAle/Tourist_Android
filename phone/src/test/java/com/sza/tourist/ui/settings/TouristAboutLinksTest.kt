package com.sza.tourist.ui.settings

import com.sza.tourist.domain.model.WatchFaceLinks
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class TouristAboutLinksTest {

    @Test
    fun `author block constants follow ABOUT-PAGE rule 3`() {
        assertEquals("Serhii Zhyhunenko", TouristAboutLinks.AUTHOR_NAME)
        assertEquals("https://sza.od.ua", TouristAboutLinks.AUTHOR_SITE_URL)
    }

    @Test
    fun `product site and guide URLs resolve for en ru and uk`() {
        assertEquals("https://serzhyale.github.io/Tourist_Android/", TouristAboutLinks.productSiteUrl("en"))
        assertEquals("https://serzhyale.github.io/Tourist_Android/ru/", TouristAboutLinks.productSiteUrl("ru-RU"))
        assertEquals("https://serzhyale.github.io/Tourist_Android/uk/", TouristAboutLinks.productSiteUrl("uk_UA"))
        assertEquals("https://serzhyale.github.io/Tourist_Android/", TouristAboutLinks.productSiteUrl("de"))

        assertEquals("https://serzhyale.github.io/Tourist_Android/guide.html", TouristAboutLinks.guideUrl("en"))
        assertEquals("https://serzhyale.github.io/Tourist_Android/ru/guide.html", TouristAboutLinks.guideUrl("ru"))
        assertEquals("https://serzhyale.github.io/Tourist_Android/uk/guide.html", TouristAboutLinks.guideUrl("uk"))
    }

    @Test
    fun `companion links point to Google Play when installed from Play and live guide otherwise`() {
        assertTrue(TouristAboutLinks.isGooglePlayInstaller("com.android.vending"))
        assertFalse(TouristAboutLinks.isGooglePlayInstaller("org.fdroid.fdroid"))
        assertFalse(TouristAboutLinks.isGooglePlayInstaller(null))

        assertEquals(
            WatchFaceLinks.WATCH_APP_WEB_URL,
            TouristAboutLinks.watchAppAboutUrl(installedFromPlay = true, languageTag = "ru")
        )
        assertEquals(
            "https://serzhyale.github.io/Tourist_Android/ru/guide.html#watch",
            TouristAboutLinks.watchAppAboutUrl(installedFromPlay = false, languageTag = "ru")
        )

        assertEquals(
            WatchFaceLinks.WEB_URL,
            TouristAboutLinks.watchFaceAboutUrl(installedFromPlay = true, languageTag = "uk")
        )
        assertEquals(
            "https://serzhyale.github.io/Tourist_Android/uk/guide.html#watch",
            TouristAboutLinks.watchFaceAboutUrl(installedFromPlay = false, languageTag = "uk")
        )
    }
}

package com.sza.tourist.wear.ui.settings

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * Verifies the watch settings destination catalog across permission combinations.
 */
class SettingsDestinationCatalogTest {

    @Test
    fun `watch with permissions lists Screen, Other, Permissions, About`() {
        val routes = SettingsDestinationCatalog.destinations(hasPermissionRows = true)

        assertEquals(
            listOf(
                SettingsRoutes.SCREEN,
                SettingsRoutes.OTHER,
                SettingsRoutes.PERMISSIONS,
                SettingsRoutes.ABOUT
            ),
            routes
        )
    }

    @Test
    fun `watch without permissions keeps Screen, Other and About`() {
        val routes = SettingsDestinationCatalog.destinations(hasPermissionRows = false)

        assertEquals(
            listOf(SettingsRoutes.SCREEN, SettingsRoutes.OTHER, SettingsRoutes.ABOUT),
            routes
        )
    }

    @Test
    fun `other settings is always listed because it hosts Disable animations and Power saving`() {
        val routes = SettingsDestinationCatalog.destinations(hasPermissionRows = false)

        assertTrue(routes.contains(SettingsRoutes.OTHER))
        assertFalse(routes.contains(SettingsRoutes.PERMISSIONS))
    }

    @Test
    fun `permissions row follows its rows and About stays last`() {
        val routes = SettingsDestinationCatalog.destinations(hasPermissionRows = true)

        assertTrue(routes.contains(SettingsRoutes.PERMISSIONS))
        assertEquals(SettingsRoutes.ABOUT, routes.last())
    }
}

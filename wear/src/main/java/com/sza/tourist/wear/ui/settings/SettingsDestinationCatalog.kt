package com.sza.tourist.wear.ui.settings

/**
 * S3362: which settings pages the root menu offers, decided by the same answers that decide whether
 * their content exists.
 */
object SettingsDestinationCatalog {

    /**
     * The routes of the settings root menu, in the order they are drawn.
     *
     * `OTHER` always appears because it holds Disable animations and Power saving regardless of
     * whether the watch carries an accelerometer.
     *
     * @param hasPermissionRows S3226: true when the merged manifest declares permissions to manage.
     */
    fun destinations(
        hasPermissionRows: Boolean
    ): List<String> = buildList {
        add(SettingsRoutes.SCREEN)
        add(SettingsRoutes.OTHER)
        if (hasPermissionRows) {
            add(SettingsRoutes.PERMISSIONS)
        }
        add(SettingsRoutes.ABOUT)
    }
}

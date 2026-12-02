package com.sza.tourist.wear.ui.settings

/**
 * Navigation addresses inside the watch Settings subtree.
 *
 * Trimmed to the kit: screen, other (auto-rotation), permissions, and about.
 */
object SettingsRoutes {
    const val SCREEN = "settings/screen"
    const val OTHER = "settings/other"

    /** S3226: the permissions of an install past its first run - shown only where a build asks for any. */
    const val PERMISSIONS = "settings/permissions"

    /** ABOUT-PAGE 1.1: the watch About screen, moved under Settings to match FMS_A. */
    const val ABOUT = "settings/about"
}

package com.sza.tourist.wear.domain.permission

import com.sza.tourist.wear.domain.onboarding.WearOnboardingPermissionStep

/**
 * A permission the settings screen lets the user revisit after the install, and the first-run steps it
 * is made of.
 *
 * Heart rate and activity recognition are one sensors row here and two pages during onboarding,
 * mirroring FastMediaSorter S3226 so a user looking for sensors after install finds one switch.
 */
enum class WearPermissionGroup(val steps: List<WearOnboardingPermissionStep>) {
    LOCATION(listOf(WearOnboardingPermissionStep.LOCATION)),
    SENSORS(listOf(WearOnboardingPermissionStep.HEART_RATE, WearOnboardingPermissionStep.ACTIVITY)),
    NOTIFICATIONS(listOf(WearOnboardingPermissionStep.NOTIFICATIONS)),
}

/** A group this build can actually ask for, with only the permissions that apply on this watch. */
data class WearPlannedPermissionGroup(
    val group: WearPermissionGroup,
    val permissions: List<String>,
)

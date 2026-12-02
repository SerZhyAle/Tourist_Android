package com.sza.tourist.wear.domain.onboarding

import android.Manifest
import android.os.Build

/**
 * One permission a step may ask for, and the API range in which the platform knows it.
 *
 * The bounds mirror the `minSdkVersion` / `maxSdkVersion` attributes of the flavor manifest: outside
 * them the permission is either unknown to the platform or replaced by its successor, so asking for it
 * would read back as a refusal that never happened.
 */
data class WearOnboardingPermissionCandidate(
    val permission: String,
    val minSdk: Int = Build.VERSION_CODES.BASE,
    val maxSdk: Int = Int.MAX_VALUE,
)

/**
 * The first-run permission walk, in the order the steps are asked.
 *
 * A step is one group the user decides about once - fine and coarse location are one question, not two.
 * Whether a build asks a step at all is decided by its merged manifest, never here (S3186 ADR-1).
 *
 * Trimmed to Tourist's kit capabilities: location, heart rate (sideload-only in merged manifest),
 * physical activity, and notifications (for the running stopwatch ongoing activity on API 33+).
 */
enum class WearOnboardingPermissionStep(val candidates: List<WearOnboardingPermissionCandidate>) {
    LOCATION(
        listOf(
            WearOnboardingPermissionCandidate(Manifest.permission.ACCESS_FINE_LOCATION),
            WearOnboardingPermissionCandidate(Manifest.permission.ACCESS_COARSE_LOCATION),
        )
    ),
    HEART_RATE(
        listOf(
            WearOnboardingPermissionCandidate(
                Manifest.permission.BODY_SENSORS,
                maxSdk = Build.VERSION_CODES.VANILLA_ICE_CREAM
            ),
            WearOnboardingPermissionCandidate(
                PERMISSION_READ_HEART_RATE,
                minSdk = Build.VERSION_CODES.BAKLAVA
            ),
        )
    ),
    // Below API 29 activity recognition is granted at install time, so there is nothing to ask.
    ACTIVITY(
        listOf(
            WearOnboardingPermissionCandidate(
                Manifest.permission.ACTIVITY_RECOGNITION,
                minSdk = Build.VERSION_CODES.Q
            )
        )
    ),
    NOTIFICATIONS(
        listOf(
            WearOnboardingPermissionCandidate(
                Manifest.permission.POST_NOTIFICATIONS,
                minSdk = Build.VERSION_CODES.TIRAMISU
            )
        )
    ),
}

/** A step this build will actually ask, with only the permissions that apply on this watch. */
data class WearOnboardingPlannedStep(
    val step: WearOnboardingPermissionStep,
    val permissions: List<String>,
)

private const val PERMISSION_READ_HEART_RATE = "android.permission.health.READ_HEART_RATE"

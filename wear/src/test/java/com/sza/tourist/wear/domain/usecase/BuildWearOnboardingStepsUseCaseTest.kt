package com.sza.tourist.wear.domain.usecase

import android.Manifest
import com.sza.tourist.wear.domain.onboarding.WearOnboardingPermissionStep
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class BuildWearOnboardingStepsUseCaseTest {

    private val useCase = BuildWearOnboardingStepsUseCase()

    private val noLegalManifest = setOf(
        Manifest.permission.ACCESS_FINE_LOCATION,
        Manifest.permission.ACCESS_COARSE_LOCATION,
        Manifest.permission.BODY_SENSORS,
        PERMISSION_READ_HEART_RATE,
        Manifest.permission.ACTIVITY_RECOGNITION,
        Manifest.permission.POST_NOTIFICATIONS,
    )

    private val storeManifest = setOf(
        Manifest.permission.ACCESS_FINE_LOCATION,
        Manifest.permission.ACCESS_COARSE_LOCATION,
        Manifest.permission.ACTIVITY_RECOGNITION,
        Manifest.permission.POST_NOTIFICATIONS,
    )

    @Test
    fun `a build that declares nothing sensitive walks no steps`() {
        assertTrue(useCase(emptySet(), API_33).isEmpty())
    }

    @Test
    fun `the noLegal build on API 33 asks every group in catalog order`() {
        val steps = useCase(noLegalManifest, API_33)

        assertEquals(WearOnboardingPermissionStep.entries, steps.map { it.step })
        assertEquals(
            listOf(
                Manifest.permission.ACCESS_FINE_LOCATION,
                Manifest.permission.ACCESS_COARSE_LOCATION,
            ),
            steps.first().permissions
        )
        assertEquals(
            listOf(Manifest.permission.BODY_SENSORS),
            steps.single { it.step == WearOnboardingPermissionStep.HEART_RATE }.permissions
        )
    }

    @Test
    fun `API 28 skips activity recognition and notifications the platform does not know yet`() {
        val steps = useCase(noLegalManifest, API_28)

        assertEquals(
            listOf(WearOnboardingPermissionStep.LOCATION, WearOnboardingPermissionStep.HEART_RATE),
            steps.map { it.step }
        )
    }

    @Test
    fun `API 36 asks the granular heart-rate permission only`() {
        val heartRate = useCase(noLegalManifest, API_36).single { it.step == WearOnboardingPermissionStep.HEART_RATE }

        assertEquals(listOf(PERMISSION_READ_HEART_RATE), heartRate.permissions)
    }

    @Test
    fun `the store build omits heart rate while keeping location, activity and notifications on API 33`() {
        val steps = useCase(storeManifest, API_33)

        assertEquals(
            listOf(
                WearOnboardingPermissionStep.LOCATION,
                WearOnboardingPermissionStep.ACTIVITY,
                WearOnboardingPermissionStep.NOTIFICATIONS,
            ),
            steps.map { it.step }
        )
    }

    private companion object {
        const val API_28 = 28
        const val API_33 = 33
        const val API_36 = 36
        const val PERMISSION_READ_HEART_RATE = "android.permission.health.READ_HEART_RATE"
    }
}

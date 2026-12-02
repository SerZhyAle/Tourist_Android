package com.sza.tourist.wear.domain.usecase

import android.Manifest
import com.sza.tourist.wear.domain.permission.WearPermissionGroup
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class BuildWearPermissionGroupsUseCaseTest {

    private val useCase = BuildWearPermissionGroupsUseCase(BuildWearOnboardingStepsUseCase())

    private val noLegalManifest = setOf(
        Manifest.permission.ACCESS_FINE_LOCATION,
        Manifest.permission.ACCESS_COARSE_LOCATION,
        Manifest.permission.BODY_SENSORS,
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
    fun `an empty manifest shows no rows so the settings entry disappears with them`() {
        assertTrue(useCase(emptySet(), API_33).isEmpty())
    }

    @Test
    fun `the noLegal build shows all three groups in catalog order`() {
        val rows = useCase(noLegalManifest, API_33)

        assertEquals(WearPermissionGroup.entries, rows.map { it.group })
    }

    @Test
    fun `heart rate and activity recognition are one sensors row`() {
        val sensors = useCase(noLegalManifest, API_33).single { it.group == WearPermissionGroup.SENSORS }

        assertEquals(
            listOf(Manifest.permission.BODY_SENSORS, Manifest.permission.ACTIVITY_RECOGNITION),
            sensors.permissions
        )
    }

    @Test
    fun `the store build keeps sensors row with activity recognition only`() {
        val sensors = useCase(storeManifest, API_33).single { it.group == WearPermissionGroup.SENSORS }

        assertEquals(listOf(Manifest.permission.ACTIVITY_RECOGNITION), sensors.permissions)
    }

    private companion object {
        const val API_33 = 33
    }
}

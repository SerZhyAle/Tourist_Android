package com.sza.tourist.wear

import com.sza.tourist.wear.capability.StoreWearRestrictedCapabilities
import com.sza.tourist.wear.domain.catalog.WearAppCatalog
import com.sza.tourist.wear.domain.model.WearAppId
import com.sza.tourist.wear.domain.model.WearDestinationId
import com.sza.tourist.wear.domain.model.WearLaunchAddress
import com.sza.tourist.wear.domain.model.WearLaunchTarget
import com.sza.tourist.wear.domain.tourist.WearTouristFocusRequests
import com.sza.tourist.wear.domain.usecase.ResolveWearLaunchAddressUseCase
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.File

/**
 * S3178 / owner decision 4.3 (S0008), narrowed by S0064 (owner, 2026-11-14): the store boundary asserted
 * from inside the variant that ships through Google Play.
 *
 * In `wear/src/testStore/` rather than in the shared test set on purpose: the subject is the answer THIS
 * variant gives, and a shared test could only assert it by constructing the implementation it wants, which
 * proves nothing about which one the build binds. Its mirror is `NoLegalBoundaryTest`.
 *
 * Modelled on FastMediaSorter's `StoreBoundaryTest`; the composition differs because the decision does:
 * the Tourist dashboard, SOS and the water flashlight are offered, and the dashboard's body-sensor readings
 * (heart rate, body temperature) are withheld.
 */
class StoreBoundaryTest {

    private val capabilities = StoreWearRestrictedCapabilities()

    @Test
    fun `the dashboard is offered by the store build without the body-sensor readings`() {
        assertTrue("health features", capabilities.offersHealthFeatures)
        assertFalse("body-sensor readings", capabilities.offersBodySensorReadings)
    }

    @Test
    fun `the screen takeover pair is offered by the store build`() {
        assertTrue("screen takeover programs", capabilities.offersScreenTakeoverPrograms)
    }

    @Test
    fun `the apps list is the whole kit`() {
        assertEquals(
            listOf(WearAppId.TOURIST, WearAppId.WATER_FLASHLIGHT, WearAppId.SOS, WearAppId.STOPWATCH),
            WearAppCatalog.apps(capabilities).map { it.id }
        )
    }

    @Test
    fun `an outside caller can reach every destination in the store build`() {
        val resolver = ResolveWearLaunchAddressUseCase(capabilities, WearTouristFocusRequests())

        WearDestinationId.entries.forEach { destination ->
            assertEquals(
                WearLaunchAddress.Screen(destination),
                resolver(WearLaunchTarget.Destination(destination))
            )
        }
    }

    /**
     * The manifest half of the boundary, read from the files this repository contributes. The merged
     * manifest of a built store variant is read back separately (S0008 acceptance); this guards the
     * sources that produce it.
     */
    @Test
    fun `the store manifest removes the body sensors and the shared one declares only the dashboard rest`() {
        val root = repositoryRoot()
        val store = File(root, "wear/src/store/AndroidManifest.xml").readText()
        val main = File(root, "wear/src/main/AndroidManifest.xml").readText()

        WITHHELD.forEach { permission ->
            assertTrue("store must remove $permission", store.removes(permission))
            assertFalse("shared manifest must not declare $permission", main.contains(permission))
        }
        DASHBOARD.forEach { permission ->
            assertFalse("store must not remove $permission", store.contains(permission))
            assertTrue("shared manifest must declare $permission", main.contains("\"$permission\""))
        }
    }

    private fun String.removes(permission: String): Boolean =
        Regex("""<uses-permission\s+android:name="${Regex.escape(permission)}"\s+tools:node="remove"\s*/>""")
            .containsMatchIn(this)

    private fun repositoryRoot(): File {
        var dir: File? = File(System.getProperty("user.dir") ?: ".")
        while (dir != null) {
            if (File(dir, "settings.gradle.kts").isFile) return dir
            dir = dir.parentFile
        }
        error("Could not locate repository root from ${System.getProperty("user.dir")}")
    }

    private companion object {
        val WITHHELD = listOf(
            "android.permission.BODY_SENSORS",
            "android.permission.health.READ_HEART_RATE",
            "android.permission.USE_FULL_SCREEN_INTENT",
        )
        val DASHBOARD = listOf(
            "android.permission.ACTIVITY_RECOGNITION",
            "android.permission.ACCESS_FINE_LOCATION",
            "android.permission.ACCESS_COARSE_LOCATION",
        )
    }
}

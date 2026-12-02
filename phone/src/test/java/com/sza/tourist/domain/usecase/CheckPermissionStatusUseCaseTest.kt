package com.sza.tourist.domain.usecase

import android.Manifest
import android.app.Activity
import android.os.Build
import com.sza.tourist.domain.model.PermissionEntry
import com.sza.tourist.domain.model.PermissionGrantKind
import com.sza.tourist.domain.model.PermissionGroup
import com.sza.tourist.domain.model.PermissionStatus
import com.sza.tourist.domain.repository.PermissionRequestMarkerRepository
import io.mockk.every
import io.mockk.mockk
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotEquals
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config

/**
 * Covers the status matrix of [CheckPermissionStatusUseCase].
 */
@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34])
class CheckPermissionStatusUseCaseTest {

    private val app = RuntimeEnvironment.getApplication()
    private val marker = FakeRequestMarkerRepository()
    private val useCase = CheckPermissionStatusUseCase(app, marker)

    @Test
    fun `granted permission reports GRANTED`() {
        shadowOf(app).grantPermissions(Manifest.permission.CAMERA)
        val entry = entryOf(Manifest.permission.CAMERA)

        assertEquals(PermissionStatus.GRANTED, useCase(activityWithRationale(false), entry))
    }

    @Test
    fun `ungranted permission without marker reports NOT_YET_REQUESTED whatever the rationale says`() {
        val entry = entryOf(Manifest.permission.POST_NOTIFICATIONS)

        assertEquals(PermissionStatus.NOT_YET_REQUESTED, useCase(activityWithRationale(false), entry))
        assertEquals(PermissionStatus.NOT_YET_REQUESTED, useCase(activityWithRationale(true), entry))
    }

    @Test
    fun `ungranted permission with marker and rationale reports DENIED`() {
        val entry = entryOf(Manifest.permission.POST_NOTIFICATIONS)
        marker.markRequested(entry.id)

        assertEquals(PermissionStatus.DENIED, useCase(activityWithRationale(true), entry))
    }

    @Test
    fun `ungranted permission with marker and no rationale reports PERMANENTLY_DENIED`() {
        val entry = entryOf(Manifest.permission.POST_NOTIFICATIONS)
        marker.markRequested(entry.id)

        assertEquals(PermissionStatus.PERMANENTLY_DENIED, useCase(activityWithRationale(false), entry))
    }

    @Test
    fun `special permissions never report PERMANENTLY_DENIED`() {
        val specials = listOf(
            Manifest.permission.SYSTEM_ALERT_WINDOW,
            Manifest.permission.REQUEST_IGNORE_BATTERY_OPTIMIZATIONS,
            Manifest.permission.SCHEDULE_EXACT_ALARM,
        )
        specials.forEach { manifestName ->
            val entry = entryOf(manifestName).copy(grantKind = PermissionGrantKind.SYSTEM_SCREEN)
            marker.markRequested(entry.id)

            assertNotEquals(
                "special permission $manifestName must not resolve through the rationale reading",
                PermissionStatus.PERMANENTLY_DENIED,
                useCase(activityWithRationale(false), entry),
            )
        }
    }

    @Test
    fun `per-use consent always reports ASKED_EACH_TIME`() {
        val entry = entryOf(Manifest.permission.CAMERA).copy(grantKind = PermissionGrantKind.PER_USE_CONSENT)
        assertEquals(PermissionStatus.ASKED_EACH_TIME, useCase(activityWithRationale(false), entry))
    }

    @Test
    fun `entry outside its SDK window reports NOT_APPLICABLE`() {
        val entry = entryOf(Manifest.permission.POST_NOTIFICATIONS).copy(minSdk = Build.VERSION.SDK_INT + 1)

        assertEquals(PermissionStatus.NOT_APPLICABLE, useCase(activityWithRationale(false), entry))
    }

    private fun entryOf(manifestName: String) = PermissionEntry(
        id = manifestName.substringAfterLast('.').lowercase(),
        manifestName = manifestName,
        titleRes = 0,
        descriptionRes = 0,
        group = PermissionGroup.SYSTEM,
        optional = false,
    )

    private fun activityWithRationale(showRationale: Boolean): Activity {
        val activity = mockk<Activity>(relaxed = true)
        every { activity.shouldShowRequestPermissionRationale(any()) } returns showRationale
        return activity
    }
}

private class FakeRequestMarkerRepository : PermissionRequestMarkerRepository {

    private val requested = mutableSetOf<String>()

    override fun wasRequested(permissionId: String): Boolean = permissionId in requested

    override fun markRequested(permissionId: String) {
        requested += permissionId
    }
}

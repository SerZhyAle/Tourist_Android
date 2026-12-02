package com.sza.tourist.domain.usecase

import com.sza.tourist.R
import com.sza.tourist.data.permissions.PermissionRegistryRepositoryImpl
import com.sza.tourist.domain.model.PermissionRow
import com.sza.tourist.domain.repository.PermissionRequestMarkerRepository
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config

/**
 * Verifies [BuildPermissionRowsUseCase] groups primary Location permissions under their group
 * heading and optional kit permissions under [R.string.perm_group_optional].
 */
@RunWith(RobolectricTestRunner::class)
@Config(sdk = [33])
class BuildPermissionRowsUseCaseTest {

    private val app = RuntimeEnvironment.getApplication()
    private val registry = PermissionRegistryRepositoryImpl()
    private val marker = object : PermissionRequestMarkerRepository {
        override fun wasRequested(permissionId: String) = false
        override fun markRequested(permissionId: String) = Unit
    }
    private val useCase = BuildPermissionRowsUseCase(registry, CheckPermissionStatusUseCase(app, marker))

    @Test
    fun `builds location header followed by optional permissions header on API 33`() {
        val entries = registry.getEntries()
        val rows = useCase(entries, app)

        val headers = rows.filterIsInstance<PermissionRow.Header>().map { it.header.titleRes }
        assertEquals(listOf(R.string.perm_group_location, R.string.perm_group_optional), headers)

        val entryIds = rows.filterIsInstance<PermissionRow.Entry>().map { it.entry.id }
        assertEquals(entries.size, entryIds.size)
        assertTrue(entryIds.containsAll(listOf("access_fine_location", "access_coarse_location", "camera", "post_notifications", "activity_recognition", "read_media_audio")))
    }
}

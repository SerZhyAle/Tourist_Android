package com.sza.tourist.data.permissions

import android.Manifest
import com.sza.tourist.R
import com.sza.tourist.domain.model.PermissionGroup
import com.sza.tourist.domain.model.PermissionTask
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config

/**
 * Unit tests for [PermissionRegistryRepositoryImpl]: SDK-range filtering (minSdk/maxSdk),
 * group derivation, S2013 Tourist location disclosure, and S4006 per-entry rationale paragraphs.
 */
@RunWith(RobolectricTestRunner::class)
@Config(sdk = [33])
class PermissionRegistryRepositoryImplTest {

    private val repo = PermissionRegistryRepositoryImpl()

    @Test
    fun `getEntries excludes entries outside SDK window on API 33`() {
        val ids = repo.getEntries().map { it.id }.toSet()
        // READ_EXTERNAL_STORAGE has maxSdk=32 -> excluded on 33.
        assertFalse("read_external_storage" in ids)
        // READ_MEDIA_AUDIO and POST_NOTIFICATIONS require minSdk=33 -> included on 33.
        assertTrue("read_media_audio" in ids)
        assertTrue("post_notifications" in ids)
        assertTrue("access_fine_location" in ids)
        assertTrue("access_coarse_location" in ids)
        assertTrue("camera" in ids)
        assertTrue("activity_recognition" in ids)
    }

    @Test
    @Config(sdk = [31])
    fun `getEntries swaps READ_MEDIA_AUDIO for READ_EXTERNAL_STORAGE and hides POST_NOTIFICATIONS on API 31`() {
        val ids = repo.getEntries().map { it.id }.toSet()
        assertTrue("read_external_storage" in ids)
        assertFalse("read_media_audio" in ids)
        assertFalse("post_notifications" in ids)
        assertTrue("activity_recognition" in ids)
    }

    @Test
    fun `getGroups covers every group that has applicable entries in declaration order`() {
        val groups = repo.getGroups().map { it.group }
        val entryGroups = repo.getEntries().map { it.group }.toSet()
        assertTrue(groups.containsAll(entryGroups))
        val declarationOrder = PermissionGroup.entries.filter { it in groups.toSet() }
        assertEquals(declarationOrder, groups)
    }

    @Test
    fun `S2013 location entries use Tourist build-accurate wording`() {
        val fine = repo.getEntries().first { it.id == "access_fine_location" }
        assertEquals(R.string.perm_title_location_extended, fine.titleRes)
        assertEquals(R.string.perm_desc_location_extended, fine.descriptionRes)
        assertEquals(R.string.perm_rationale_location_extended, fine.rationaleRes)

        val coarse = repo.getEntries().first { it.id == "access_coarse_location" }
        assertEquals(R.string.perm_title_access_coarse_location, coarse.titleRes)
        assertEquals(R.string.perm_desc_access_coarse_location_extended, coarse.descriptionRes)
        assertEquals(R.string.perm_rationale_access_coarse_location_extended, coarse.rationaleRes)
    }

    @Test
    fun `S4006 every registered permission resolves to its own in-app rationale paragraph`() {
        val expected = mapOf(
            Manifest.permission.ACCESS_FINE_LOCATION to R.string.perm_rationale_location_extended,
            Manifest.permission.ACCESS_COARSE_LOCATION to R.string.perm_rationale_access_coarse_location_extended,
            Manifest.permission.CAMERA to R.string.perm_rationale_camera,
            Manifest.permission.POST_NOTIFICATIONS to R.string.perm_rationale_post_notifications,
            Manifest.permission.ACTIVITY_RECOGNITION to R.string.perm_rationale_activity_recognition,
            Manifest.permission.READ_MEDIA_AUDIO to R.string.perm_rationale_read_media_audio,
            Manifest.permission.READ_EXTERNAL_STORAGE to R.string.perm_rationale_read_external_storage,
        )
        expected.forEach { (permission, paragraph) ->
            val rationale = repo.getRationale(permission)
            assertNotNull("Missing rationale for $permission", rationale)
            assertEquals(permission, paragraph, rationale!!.detailRes)
        }
    }

    @Test
    fun `task addenda resolve for shade shortcut, SOS, and stopwatch music`() {
        assertEquals(
            R.string.perm_addendum_post_notifications_flashlight_shortcut,
            repo.getRationale(Manifest.permission.POST_NOTIFICATIONS, PermissionTask.FLASHLIGHT_SHORTCUT)?.taskAddendumRes,
        )
        assertEquals(
            R.string.perm_addendum_post_notifications_sos,
            repo.getRationale(Manifest.permission.POST_NOTIFICATIONS, PermissionTask.SOS_SIGNAL)?.taskAddendumRes,
        )
        assertEquals(
            R.string.perm_addendum_audio_stopwatch_music,
            repo.getRationale(Manifest.permission.READ_MEDIA_AUDIO, PermissionTask.STOPWATCH_MUSIC)?.taskAddendumRes,
        )
        assertEquals(
            R.string.perm_addendum_audio_stopwatch_music,
            repo.getRationale(Manifest.permission.READ_EXTERNAL_STORAGE, PermissionTask.STOPWATCH_MUSIC)?.taskAddendumRes,
        )
    }
}

package com.sza.tourist.data.permissions

import android.Manifest
import android.os.Build
import androidx.annotation.VisibleForTesting
import com.sza.tourist.R
import com.sza.tourist.domain.model.PermissionEntry
import com.sza.tourist.domain.model.PermissionGroup
import com.sza.tourist.domain.model.PermissionGroupHeader
import com.sza.tourist.domain.model.PermissionRationale
import com.sza.tourist.domain.model.PermissionTask
import com.sza.tourist.domain.repository.PermissionRegistryRepository
import javax.inject.Inject
import javax.inject.Singleton

/**
 * Single registry of every runtime permission Tourist declares on the phone (FastMediaSorter S1436,
 * S2013, S4006).
 *
 * Every entry matches a `<uses-permission>` declared in `phone/src/main/AndroidManifest.xml`, and
 * carries both the short row wording and the full in-app rationale paragraph shown when the app asks
 * for it. Location wording names the foreground-only Tourist dashboard telemetry and Open-Meteo
 * weather lookup that this build performs (S2013).
 */
@Singleton
class PermissionRegistryRepositoryImpl @Inject constructor() : PermissionRegistryRepository {

    private val allEntries = listOf(
        // LOCATION
        PermissionEntry(
            id = "access_fine_location",
            manifestName = Manifest.permission.ACCESS_FINE_LOCATION,
            titleRes = R.string.perm_title_location_extended,
            descriptionRes = R.string.perm_desc_location_extended,
            group = PermissionGroup.LOCATION,
            optional = false,
            minSdk = 23,
            rationaleRes = R.string.perm_rationale_location_extended,
        ),
        PermissionEntry(
            id = "access_coarse_location",
            manifestName = Manifest.permission.ACCESS_COARSE_LOCATION,
            titleRes = R.string.perm_title_access_coarse_location,
            descriptionRes = R.string.perm_desc_access_coarse_location_extended,
            group = PermissionGroup.LOCATION,
            optional = false,
            minSdk = 23,
            rationaleRes = R.string.perm_rationale_access_coarse_location_extended,
        ),
        // CAMERA
        PermissionEntry(
            id = "camera",
            manifestName = Manifest.permission.CAMERA,
            titleRes = R.string.perm_title_camera,
            descriptionRes = R.string.perm_desc_camera,
            group = PermissionGroup.CAMERA,
            optional = true,
            rationaleRes = R.string.perm_rationale_camera,
        ),
        // NOTIFICATION
        PermissionEntry(
            id = "post_notifications",
            manifestName = Manifest.permission.POST_NOTIFICATIONS,
            titleRes = R.string.perm_title_post_notifications,
            descriptionRes = R.string.perm_desc_post_notifications,
            group = PermissionGroup.NOTIFICATION,
            optional = true,
            minSdk = 33,
            rationaleRes = R.string.perm_rationale_post_notifications,
            taskAddenda = mapOf(
                PermissionTask.FLASHLIGHT_SHORTCUT to R.string.perm_addendum_post_notifications_flashlight_shortcut,
                PermissionTask.SOS_SIGNAL to R.string.perm_addendum_post_notifications_sos,
            ),
        ),
        // SYSTEM (ACTIVITY_RECOGNITION is declared in both store and noLegal variants, owner decision 4.3)
        PermissionEntry(
            id = "activity_recognition",
            manifestName = Manifest.permission.ACTIVITY_RECOGNITION,
            titleRes = R.string.perm_title_activity_recognition,
            descriptionRes = R.string.perm_desc_activity_recognition,
            group = PermissionGroup.SYSTEM,
            optional = true,
            minSdk = 29,
            rationaleRes = R.string.perm_rationale_activity_recognition,
        ),
        // STORAGE (stopwatch background music picker)
        PermissionEntry(
            id = "read_media_audio",
            manifestName = Manifest.permission.READ_MEDIA_AUDIO,
            titleRes = R.string.perm_title_read_media_audio,
            descriptionRes = R.string.perm_desc_read_media_audio,
            group = PermissionGroup.STORAGE,
            optional = true,
            minSdk = 33,
            rationaleRes = R.string.perm_rationale_read_media_audio,
            taskAddenda = mapOf(
                PermissionTask.STOPWATCH_MUSIC to R.string.perm_addendum_audio_stopwatch_music,
            ),
        ),
        PermissionEntry(
            id = "read_external_storage",
            manifestName = Manifest.permission.READ_EXTERNAL_STORAGE,
            titleRes = R.string.perm_title_read_external_storage,
            descriptionRes = R.string.perm_desc_read_external_storage,
            group = PermissionGroup.STORAGE,
            optional = true,
            minSdk = 23,
            maxSdk = 32,
            rationaleRes = R.string.perm_rationale_read_external_storage,
            taskAddenda = mapOf(
                PermissionTask.STOPWATCH_MUSIC to R.string.perm_addendum_audio_stopwatch_music,
            ),
        ),
    )

    override fun getEntries(): List<PermissionEntry> =
        allEntries.filter { entry ->
            entry.minSdk <= Build.VERSION.SDK_INT && entry.maxSdk >= Build.VERSION.SDK_INT
        }

    override fun getRationale(manifestName: String, task: PermissionTask?): PermissionRationale? {
        // Matched against the raw list, not getEntries(): an explanation is asked for at the moment the
        // work needs the permission, and a row filtered out by an SDK window would otherwise return null.
        val entry = allEntries.firstOrNull { it.manifestName == manifestName } ?: return null
        return PermissionRationale(
            titleRes = entry.titleRes,
            summaryRes = entry.descriptionRes,
            detailRes = entry.rationaleRes ?: entry.descriptionRes,
            taskAddendumRes = task?.let { entry.taskAddenda[it] },
        )
    }

    override fun getGroups(): List<PermissionGroupHeader> {
        val applicableGroups = allEntries
            .filter { it.minSdk <= Build.VERSION.SDK_INT && it.maxSdk >= Build.VERSION.SDK_INT }
            .map { it.group }
            .toSet()
        return PermissionGroup.entries
            .filter { it in applicableGroups }
            .map { group ->
                PermissionGroupHeader(
                    group = group,
                    titleRes = when (group) {
                        PermissionGroup.LOCATION -> R.string.perm_group_location
                        PermissionGroup.CAMERA -> R.string.perm_group_camera
                        PermissionGroup.NOTIFICATION -> R.string.perm_group_notification
                        PermissionGroup.SYSTEM -> R.string.perm_group_system
                        PermissionGroup.STORAGE -> R.string.perm_group_storage
                    },
                )
            }
    }

    @get:VisibleForTesting
    val allRowManifestNames: Set<String>
        get() = allEntries.map { it.manifestName }.toSet()

    @get:VisibleForTesting
    val entriesForBuild: List<PermissionEntry>
        get() = allEntries
}

package com.sza.tourist.data.permissions

import android.content.Context
import android.content.SharedPreferences
import com.sza.tourist.domain.repository.PermissionRequestMarkerRepository
import dagger.hilt.android.qualifiers.ApplicationContext
import javax.inject.Inject
import javax.inject.Singleton

/**
 * SharedPreferences-backed request marker. Reads stay synchronous because the status use case runs
 * on the main thread while building permission rows and cannot suspend.
 */
@Singleton
class PermissionRequestMarkerRepositoryImpl @Inject constructor(
    @ApplicationContext context: Context,
) : PermissionRequestMarkerRepository {

    private val prefs: SharedPreferences =
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

    override fun wasRequested(permissionId: String): Boolean =
        prefs.getBoolean(permissionId, false)

    override fun markRequested(permissionId: String) {
        prefs.edit().putBoolean(permissionId, true).apply()
    }

    private companion object {
        const val PREFS_NAME = "perm_request_marker_prefs"
    }
}

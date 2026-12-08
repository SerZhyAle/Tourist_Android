package com.sza.tourist.data.permissions

import android.Manifest
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import com.sza.tourist.domain.model.PermissionEntry
import dagger.hilt.android.qualifiers.ApplicationContext
import timber.log.Timber
import javax.inject.Inject
import javax.inject.Singleton

/**
 * S1436 / S4008: single owner of "which system screen grants this special permission".
 *
 * The caller owns the launch, because `ActivityNotFoundException` is thrown at launch time and
 * only the caller has the launcher - [appDetailsIntent] is the fallback when that happens.
 */
@Singleton
class PermissionGrantIntentFactory @Inject constructor(
    @ApplicationContext private val context: Context,
) {

    /**
     * The system screen that grants [entry], or the app details page when this SDK level has no
     * dedicated screen for it. Never null: a row whose action opens nothing would be a dead control.
     */
    fun grantIntent(entry: PermissionEntry): Intent {
        val dedicated = when (entry.manifestName) {
            Manifest.permission.SCHEDULE_EXACT_ALARM ->
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                    packageScopedIntent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM)
                } else {
                    null
                }
            Manifest.permission.REQUEST_INSTALL_PACKAGES ->
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    packageScopedIntent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES)
                } else {
                    null
                }
            Manifest.permission.SYSTEM_ALERT_WINDOW ->
                packageScopedIntent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION)
            Manifest.permission.REQUEST_IGNORE_BATTERY_OPTIMIZATIONS ->
                packageScopedIntent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS)
            Manifest.permission.BIND_NOTIFICATION_LISTENER_SERVICE ->
                Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS)
            else -> null
        }
        val target = dedicated ?: appDetailsIntent()
        Timber.d("PermissionGrantIntent: %s -> %s", entry.manifestName, target.action)
        return target
    }

    /** The app details page - the route of last resort when a dedicated screen refuses to open. */
    fun appDetailsIntent(): Intent = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
        data = Uri.fromParts("package", context.packageName, null)
    }

    /**
     * The app's own notification page. Kept apart from [grantIntent]: a permission row grants through
     * the system dialog, while a caller reporting muted notifications needs the switch that also covers
     * an app-level mute, which no permission grant lifts.
     */
    fun notificationSettingsIntent(): Intent =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                .putExtra(Settings.EXTRA_APP_PACKAGE, context.packageName)
        } else {
            appDetailsIntent()
        }

    private fun packageScopedIntent(action: String): Intent = Intent(action).apply {
        data = Uri.parse("package:${context.packageName}")
    }
}

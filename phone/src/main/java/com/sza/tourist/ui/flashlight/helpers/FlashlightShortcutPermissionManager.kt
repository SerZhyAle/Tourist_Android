package com.sza.tourist.ui.flashlight.helpers

import android.Manifest
import android.app.Activity
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import androidx.activity.result.ActivityResultLauncher
import androidx.activity.result.ActivityResultRegistryOwner
import androidx.activity.result.contract.ActivityResultContracts
import androidx.core.content.ContextCompat
import androidx.lifecycle.DefaultLifecycleObserver
import androidx.lifecycle.LifecycleOwner
import com.google.android.material.dialog.MaterialAlertDialogBuilder
import com.sza.tourist.R
import com.sza.tourist.domain.model.PermissionStatus
import com.sza.tourist.domain.model.PermissionTask
import com.sza.tourist.ui.common.permissions.PermissionDenialHandler
import com.sza.tourist.ui.common.permissions.canRequestPermission
import com.sza.tourist.ui.common.permissions.findPermissionEntry
import com.sza.tourist.ui.common.permissions.markPermissionRequested
import com.sza.tourist.ui.common.permissions.permissionRationale
import com.sza.tourist.util.findLifecycleOwner
import com.sza.tourist.util.showBoundToHost
import timber.log.Timber

/**
 * Owns what the flashlight shade shortcut's toggle row needs from the device - the notification
 * permission, and whether there is a flash unit at all.
 *
 * Registration goes through [androidx.activity.result.ActivityResultRegistry] rather than
 * `registerForActivityResult`, which is refused once the host has started - and this manager is built
 * lazily from the host's binding, well after that.
 *
 * S1436 / S4006: before firing the system dialog for `POST_NOTIFICATIONS`, shows the registry's own
 * in-app explanation paragraph with the shade-shortcut addendum, and routes permanent denials through
 * [PermissionDenialHandler] so the toggle never turns into a silent dead control.
 */
class FlashlightShortcutPermissionManager(
    private val context: Context,
    viewLifecycleOwner: LifecycleOwner?,
    private val onNotificationPermissionGranted: () -> Unit,
) {

    private val launcher: ActivityResultLauncher<String>? =
        (context.findLifecycleOwner() as? ActivityResultRegistryOwner)
            ?.activityResultRegistry
            ?.register(REGISTRY_KEY, ActivityResultContracts.RequestPermission()) { granted ->
                // Written only on a grant: a denial must leave the row off rather than on and mute.
                if (granted) {
                    onNotificationPermissionGranted()
                }
            }

    init {
        // The registry is the activity's, this manager lives only as long as the host's view; left
        // registered, the activity would keep the destroyed view's callback.
        viewLifecycleOwner?.lifecycle?.addObserver(object : DefaultLifecycleObserver {
            override fun onDestroy(owner: LifecycleOwner) {
                launcher?.unregister()
                owner.lifecycle.removeObserver(this)
            }
        }) ?: Timber.w("FlashlightShortcutPermission: no view lifecycle, launcher lives with the activity")
    }

    /** False on a device with no flash, where the row would promise what the hardware cannot do. */
    val isFlashUnitAvailable: Boolean
        get() = context.packageManager.hasSystemFeature(PackageManager.FEATURE_CAMERA_FLASH)

    /** True when the row may be switched on now; false means the explanation or settings route was shown instead. */
    fun ensureGranted(): Boolean {
        val granted = Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU ||
            ContextCompat.checkSelfPermission(
                context, Manifest.permission.POST_NOTIFICATIONS
            ) == PackageManager.PERMISSION_GRANTED
        if (!granted) {
            val activity = context.findLifecycleOwner() as? Activity
            val permissionLauncher = launcher
            if (activity == null || permissionLauncher == null) {
                Timber.w("FlashlightShortcutPermission: no activity to ask from, row stays off")
                return false
            }
            if (activity.canRequestPermission(Manifest.permission.POST_NOTIFICATIONS)) {
                showRationaleDialog(activity, permissionLauncher)
            } else {
                activity.findPermissionEntry(Manifest.permission.POST_NOTIFICATIONS)?.let { entry ->
                    PermissionDenialHandler.handle(activity, entry, PermissionStatus.PERMANENTLY_DENIED)
                }
            }
        }
        return granted
    }

    private fun showRationaleDialog(
        activity: Activity,
        permissionLauncher: ActivityResultLauncher<String>,
    ) {
        MaterialAlertDialogBuilder(activity)
            .setTitle(R.string.perm_title_post_notifications)
            .setMessage(
                activity.permissionRationale(
                    Manifest.permission.POST_NOTIFICATIONS,
                    PermissionTask.FLASHLIGHT_SHORTCUT,
                ),
            )
            .setPositiveButton(R.string.grant_permission) { _, _ ->
                activity.markPermissionRequested(Manifest.permission.POST_NOTIFICATIONS)
                permissionLauncher.launch(Manifest.permission.POST_NOTIFICATIONS)
            }
            .setNegativeButton(R.string.cancel, null)
            .showBoundToHost(activity)
    }

    private companion object {
        const val REGISTRY_KEY = "flashlight_shortcut_post_notifications"
    }
}

package com.sza.tourist.wear.util

import android.content.Intent
import android.content.pm.PackageInfo
import android.content.pm.PackageManager
import android.content.pm.ResolveInfo
import android.os.Build

/**
 * S2458: the watch module's compat seam for the [PackageManager] query APIs whose raw-int flag overloads
 * were deprecated in API 33, mirroring `phone`'s `util/PackageManagerCompat.kt`.
 *
 * Only the overloads this module calls live here. The watch reads its own merged manifest to
 * learn which permissions this edition declares, which needs `GET_PERMISSIONS`; the face-slot providers
 * ask whether a system screen has a real handler on this watch (TOURST-0133).
 */
fun PackageManager.getPackageInfoCompat(packageName: String, flags: Int = 0): PackageInfo =
    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
        getPackageInfo(packageName, PackageManager.PackageInfoFlags.of(flags.toLong()))
    } else {
        @Suppress("DEPRECATION")
        getPackageInfo(packageName, flags)
    }

/** S3558: the face-slot providers ask whether a system screen has a real handler on this watch. */
fun PackageManager.queryIntentActivitiesCompat(intent: Intent, flags: Int = 0): List<ResolveInfo> =
    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
        queryIntentActivities(intent, PackageManager.ResolveInfoFlags.of(flags.toLong()))
    } else {
        @Suppress("DEPRECATION")
        queryIntentActivities(intent, flags)
    }

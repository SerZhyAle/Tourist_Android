package com.sza.tourist.wear.util

import android.content.pm.PackageInfo
import android.content.pm.PackageManager
import android.os.Build

/**
 * S2458: the watch module's compat seam for the [PackageManager] query APIs whose raw-int flag overloads
 * were deprecated in API 33, mirroring `phone`'s `util/PackageManagerCompat.kt`.
 *
 * Only the overload this module calls lives here. The watch reads its own merged manifest to
 * learn which permissions this edition declares, which needs `GET_PERMISSIONS`.
 */
fun PackageManager.getPackageInfoCompat(packageName: String, flags: Int = 0): PackageInfo =
    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
        getPackageInfo(packageName, PackageManager.PackageInfoFlags.of(flags.toLong()))
    } else {
        @Suppress("DEPRECATION")
        getPackageInfo(packageName, flags)
    }

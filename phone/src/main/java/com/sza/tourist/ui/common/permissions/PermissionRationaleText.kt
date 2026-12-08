package com.sza.tourist.ui.common.permissions

import android.content.Context
import com.sza.tourist.R
import com.sza.tourist.domain.model.PermissionEntry
import com.sza.tourist.domain.model.PermissionRationale
import com.sza.tourist.domain.model.PermissionTask
import com.sza.tourist.domain.repository.PermissionRegistryRepository
import dagger.hilt.android.EntryPointAccessors

/**
 * S1436: the words a permission request shows, taken from the registry rather than from whichever
 * screen happens to be asking. The shell always stays the caller's - this decides the wording, never
 * whether it blocks, how long it shows, or what the buttons say.
 */
private fun Context.permissionRegistry(): PermissionRegistryRepository =
    EntryPointAccessors
        .fromApplication(applicationContext, PermissionRationaleEntryPoint::class.java)
        .permissionRegistry()

/**
 * The full explanation for [permission]: the registry's paragraph, plus the sentence declared for
 * [task] on its own line. Empty when the registry has no entry.
 */
fun Context.permissionRationale(permission: String, task: PermissionTask? = null): String =
    permissionRegistry().getRationale(permission, task)?.message(this).orEmpty()

/**
 * [permissionRationale] led by the permission's own name, for a dialog whose title is only
 * "Permissions required": the registry paragraph speaks of "this permission", which says nothing
 * until the permission is named. Empty when the registry has no entry, like [permissionRationale].
 */
fun Context.permissionRationaleNamed(permission: String, task: PermissionTask? = null): String {
    val rationale = permissionRegistry().getRationale(permission, task) ?: return ""
    val nameLine = getString(R.string.permission_dialog_name_line, getString(rationale.titleRes))
    return "$nameLine\n\n${rationale.message(this)}"
}

/**
 * The one short line a toast is allowed. When [task] declares an addendum that line is the addendum.
 */
fun Context.permissionRationaleShort(permission: String, task: PermissionTask? = null): String =
    permissionRegistry().getRationale(permission, task)
        ?.let { getString(it.taskAddendumRes ?: it.summaryRes) }
        .orEmpty()

/** Looks up the active registry entry for [permission], or null when outside this SDK window. */
fun Context.findPermissionEntry(permission: String): PermissionEntry? =
    permissionRegistry().getEntries().firstOrNull { it.manifestName == permission }

private fun PermissionRationale.message(context: Context): String {
    val base = context.getString(detailRes)
    val addendum = taskAddendumRes?.let { context.getString(it) }
    return if (addendum.isNullOrBlank()) base else "$base\n\n$addendum"
}

package com.sza.tourist.domain.repository

import com.sza.tourist.domain.model.PermissionEntry
import com.sza.tourist.domain.model.PermissionGroupHeader
import com.sza.tourist.domain.model.PermissionRationale
import com.sza.tourist.domain.model.PermissionTask

interface PermissionRegistryRepository {
    fun getEntries(): List<PermissionEntry>
    fun getGroups(): List<PermissionGroupHeader>

    /**
     * S1436: the explanation to show while asking for [manifestName] during [task] - the registry's own
     * title and description, plus the task addendum when the entry declares one.
     *
     * Null when no entry matches. That is deliberate: a call site explaining a permission the registry
     * does not know about is a defect worth seeing, not a dialog to fill with a blank string.
     */
    fun getRationale(manifestName: String, task: PermissionTask? = null): PermissionRationale?
}

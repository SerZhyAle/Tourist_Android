package com.sza.tourist.domain.usecase

import android.content.Context
import com.sza.tourist.R
import com.sza.tourist.domain.model.PermissionEntry
import com.sza.tourist.domain.model.PermissionGroupHeader
import com.sza.tourist.domain.model.PermissionRow
import com.sza.tourist.domain.repository.PermissionRegistryRepository
import javax.inject.Inject
import javax.inject.Singleton

/**
 * S1436: the single grouping rule for every permission list - required entries under their group
 * headings, optional ones under the optional heading, empty groups skipped.
 */
@Singleton
class BuildPermissionRowsUseCase @Inject constructor(
    private val registry: PermissionRegistryRepository,
    private val checkStatus: CheckPermissionStatusUseCase,
) {

    operator fun invoke(entries: List<PermissionEntry>, context: Context): List<PermissionRow> {
        val rows = mutableListOf<PermissionRow>()
        val required = entries.filterNot { it.optional }
        registry.getGroups().forEach { header ->
            val groupEntries = required.filter { it.group == header.group }
            if (groupEntries.isEmpty()) return@forEach
            rows += PermissionRow.Header(header)
            groupEntries.forEach { entry -> rows += PermissionRow.Entry(entry, checkStatus(context, entry)) }
        }

        val optional = entries.filter { it.optional }
        if (optional.isNotEmpty()) {
            // The optional heading borrows the first optional entry's group only to satisfy the header
            // type; what the user reads is the title, and these rows are deliberately not regrouped.
            rows += PermissionRow.Header(
                PermissionGroupHeader(
                    group = optional.first().group,
                    titleRes = R.string.perm_group_optional,
                ),
            )
            optional.forEach { entry -> rows += PermissionRow.Entry(entry, checkStatus(context, entry)) }
        }
        return rows
    }
}

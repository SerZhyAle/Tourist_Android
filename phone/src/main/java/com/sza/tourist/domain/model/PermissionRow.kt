package com.sza.tourist.domain.model

/**
 * One line of a permission list: a group heading, or a permission with the state it is currently in.
 *
 * S1436: it lives in the domain because permission surfaces receive their rows from
 * [com.sza.tourist.domain.usecase.BuildPermissionRowsUseCase] rather than assembling them.
 */
sealed class PermissionRow {
    data class Header(val header: PermissionGroupHeader) : PermissionRow()
    data class Entry(val entry: PermissionEntry, val status: PermissionStatus) : PermissionRow()
}

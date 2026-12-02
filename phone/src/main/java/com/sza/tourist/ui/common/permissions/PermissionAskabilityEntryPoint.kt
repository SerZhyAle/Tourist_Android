package com.sza.tourist.ui.common.permissions

import com.sza.tourist.domain.repository.PermissionRegistryRepository
import com.sza.tourist.domain.repository.PermissionRequestMarkerRepository
import dagger.hilt.EntryPoint
import dagger.hilt.InstallIn
import dagger.hilt.components.SingletonComponent

/**
 * S1206: how a hand-built helper reaches the two repositories that decide whether asking is worth it.
 */
@EntryPoint
@InstallIn(SingletonComponent::class)
internal interface PermissionAskabilityEntryPoint {
    fun permissionRegistry(): PermissionRegistryRepository
    fun permissionRequestMarker(): PermissionRequestMarkerRepository
}

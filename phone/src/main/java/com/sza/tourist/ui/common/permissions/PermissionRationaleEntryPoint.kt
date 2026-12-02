package com.sza.tourist.ui.common.permissions

import com.sza.tourist.domain.repository.PermissionRegistryRepository
import dagger.hilt.EntryPoint
import dagger.hilt.InstallIn
import dagger.hilt.components.SingletonComponent

/**
 * S1436: how a hand-constructed helper reaches the permission registry.
 */
@EntryPoint
@InstallIn(SingletonComponent::class)
internal interface PermissionRationaleEntryPoint {
    fun permissionRegistry(): PermissionRegistryRepository
}

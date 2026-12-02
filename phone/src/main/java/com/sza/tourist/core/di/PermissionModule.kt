package com.sza.tourist.core.di

import com.sza.tourist.data.permissions.PermissionRegistryRepositoryImpl
import com.sza.tourist.data.permissions.PermissionRequestMarkerRepositoryImpl
import com.sza.tourist.domain.repository.PermissionRegistryRepository
import com.sza.tourist.domain.repository.PermissionRequestMarkerRepository
import dagger.Module
import dagger.Provides
import dagger.hilt.InstallIn
import dagger.hilt.components.SingletonComponent
import javax.inject.Singleton

@Module
@InstallIn(SingletonComponent::class)
object PermissionModule {

    @Provides
    @Singleton
    fun providePermissionRegistryRepository(
        impl: PermissionRegistryRepositoryImpl,
    ): PermissionRegistryRepository = impl

    @Provides
    @Singleton
    fun providePermissionRequestMarkerRepository(
        impl: PermissionRequestMarkerRepositoryImpl,
    ): PermissionRequestMarkerRepository = impl
}

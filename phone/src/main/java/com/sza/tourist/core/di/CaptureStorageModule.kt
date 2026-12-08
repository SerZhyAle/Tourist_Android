package com.sza.tourist.core.di

import com.sza.tourist.data.transfer.local.LocalDestinationWriter
import com.sza.tourist.data.transfer.local.MediaStoreLocalDestinationWriter
import dagger.Binds
import dagger.Module
import dagger.hilt.InstallIn
import dagger.hilt.components.SingletonComponent
import javax.inject.Singleton

/**
 * Binds the scoped-storage-aware local destination writer used by the capture export chain.
 */
@Module
@InstallIn(SingletonComponent::class)
abstract class CaptureStorageModule {

    @Binds
    @Singleton
    abstract fun bindLocalDestinationWriter(
        impl: MediaStoreLocalDestinationWriter,
    ): LocalDestinationWriter
}

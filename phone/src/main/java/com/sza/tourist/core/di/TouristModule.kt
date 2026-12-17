package com.sza.tourist.core.di

import com.sza.tourist.data.tourist.TouristCounterRepositoryImpl
import com.sza.tourist.data.tourist.TouristHikeRepositoryImpl
import com.sza.tourist.data.tourist.TouristSavedSpotsRepositoryImpl
import com.sza.tourist.data.tourist.TouristTileConfigRepositoryImpl
import com.sza.tourist.data.tourist.TouristTripRepositoryImpl
import com.sza.tourist.data.tourist.WatchHealthRepositoryImpl
import com.sza.tourist.domain.repository.TouristCounterRepository
import com.sza.tourist.domain.repository.TouristHikeRepository
import com.sza.tourist.domain.repository.TouristSavedSpotsRepository
import com.sza.tourist.domain.repository.TouristTileConfigRepository
import com.sza.tourist.domain.repository.TouristTripRepository
import com.sza.tourist.domain.repository.WatchHealthRepository
import dagger.Binds
import dagger.Module
import dagger.hilt.InstallIn
import dagger.hilt.components.SingletonComponent
import javax.inject.Singleton

/**
 * Bindings for the Tourist dashboard's persisted surfaces: the trip, the tally counter and the watch
 * health holder (filled by the Data Layer bridge of S0008, `WearTouristHealthReceiver`).
 */
@Module
@InstallIn(SingletonComponent::class)
abstract class TouristModule {

    @Binds
    @Singleton
    abstract fun bindTouristTripRepository(
        impl: TouristTripRepositoryImpl,
    ): TouristTripRepository

    @Binds
    @Singleton
    abstract fun bindTouristCounterRepository(
        impl: TouristCounterRepositoryImpl,
    ): TouristCounterRepository

    @Binds
    @Singleton
    abstract fun bindWatchHealthRepository(
        impl: WatchHealthRepositoryImpl,
    ): WatchHealthRepository

    @Binds
    @Singleton
    abstract fun bindTouristSavedSpotsRepository(
        impl: TouristSavedSpotsRepositoryImpl,
    ): TouristSavedSpotsRepository

    @Binds
    @Singleton
    abstract fun bindTouristHikeRepository(
        impl: TouristHikeRepositoryImpl,
    ): TouristHikeRepository

    @Binds
    @Singleton
    abstract fun bindTouristTileConfigRepository(
        impl: TouristTileConfigRepositoryImpl,
    ): TouristTileConfigRepository
}

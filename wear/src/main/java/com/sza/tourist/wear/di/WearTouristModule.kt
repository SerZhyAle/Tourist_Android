package com.sza.tourist.wear.di

import com.sza.tourist.wear.complication.AndroidWearHikingReadingsRefresher
import com.sza.tourist.wear.data.tourist.AndroidWearInteractiveStateRepository
import com.sza.tourist.wear.data.tourist.AndroidWearTouristRepository
import com.sza.tourist.wear.data.tourist.DataLayerWearTouristSpotSyncPublisher
import com.sza.tourist.wear.data.tourist.DataLayerWearTouristWeatherRepository
import com.sza.tourist.wear.data.tourist.PreferencesWearTouristCounterRepository
import com.sza.tourist.wear.data.tourist.PreferencesWearTouristSavedSpotsRepository
import com.sza.tourist.wear.data.tourist.PreferencesWearTouristTileConfigRepository
import com.sza.tourist.wear.data.wear.AndroidWearPressureSampler
import com.sza.tourist.wear.domain.repository.WearInteractiveStateRepository
import com.sza.tourist.wear.domain.repository.WearPressureSampler
import com.sza.tourist.wear.domain.repository.WearTouristCounterRepository
import com.sza.tourist.wear.domain.repository.WearTouristRepository
import com.sza.tourist.wear.domain.repository.WearTouristSavedSpotsRepository
import com.sza.tourist.wear.domain.repository.WearTouristSpotSyncPublisher
import com.sza.tourist.wear.domain.repository.WearTouristTileConfigRepository
import com.sza.tourist.wear.domain.repository.WearTouristWeatherRepository
import com.sza.tourist.wear.domain.tourist.WearHikingReadingsRefresher
import dagger.Binds
import dagger.Module
import dagger.hilt.InstallIn
import dagger.hilt.components.SingletonComponent
import javax.inject.Singleton

/**
 * S3007: Hilt binding module for [WearTouristRepository]; S4152 adds [WearTouristWeatherRepository].
 */
@Module
@InstallIn(SingletonComponent::class)
abstract class WearTouristModule {

    @Binds
    @Singleton
    abstract fun bindWearTouristRepository(
        impl: AndroidWearTouristRepository,
    ): WearTouristRepository

    @Binds
    @Singleton
    abstract fun bindWearTouristWeatherRepository(
        impl: DataLayerWearTouristWeatherRepository,
    ): WearTouristWeatherRepository

    @Binds
    @Singleton
    abstract fun bindWearTouristCounterRepository(
        impl: PreferencesWearTouristCounterRepository,
    ): WearTouristCounterRepository

    @Binds
    @Singleton
    abstract fun bindWearTouristSavedSpotsRepository(
        impl: PreferencesWearTouristSavedSpotsRepository,
    ): WearTouristSavedSpotsRepository

    @Binds
    @Singleton
    abstract fun bindWearTouristSpotSyncPublisher(
        impl: DataLayerWearTouristSpotSyncPublisher,
    ): WearTouristSpotSyncPublisher

    @Binds
    @Singleton
    abstract fun bindWearTouristTileConfigRepository(
        impl: PreferencesWearTouristTileConfigRepository,
    ): WearTouristTileConfigRepository

    @Binds
    @Singleton
    abstract fun bindWearInteractiveStateRepository(
        impl: AndroidWearInteractiveStateRepository,
    ): WearInteractiveStateRepository

    @Binds
    @Singleton
    abstract fun bindWearPressureSampler(
        impl: AndroidWearPressureSampler,
    ): WearPressureSampler

    @Binds
    @Singleton
    abstract fun bindWearHikingReadingsRefresher(
        impl: AndroidWearHikingReadingsRefresher,
    ): WearHikingReadingsRefresher
}

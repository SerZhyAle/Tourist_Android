package com.sza.tourist.core.di

import com.google.gson.Gson
import com.sza.tourist.data.repository.DischargeRateBatteryRuntimeEstimator
import com.sza.tourist.data.settings.WearClockStyleRepositoryImpl
import com.sza.tourist.data.settings.WearFaceSlotsRepositoryImpl
import com.sza.tourist.data.wear.WatchFaceInstallRepositoryImpl
import com.sza.tourist.data.wear.WearPhoneBatteryReportSender
import com.sza.tourist.data.wear.WearTouristSpotSyncPublisher
import com.sza.tourist.data.wear.WearTouristTileSyncPublisher
import com.sza.tourist.data.wear.WearWatchBatteryReportRepositoryImpl
import com.sza.tourist.data.wear.WearableDataLayerRepositoryImpl
import com.sza.tourist.domain.repository.BatteryRuntimeEstimator
import com.sza.tourist.domain.repository.PhoneBatteryReportSender
import com.sza.tourist.domain.repository.TouristSpotSyncPublisher
import com.sza.tourist.domain.repository.TouristTileSyncPublisher
import com.sza.tourist.domain.repository.WatchBatteryReportRepository
import com.sza.tourist.domain.repository.WatchFaceInstallRepository
import com.sza.tourist.domain.repository.WearClockStyleRepository
import com.sza.tourist.domain.repository.WearFaceSlotsRepository
import com.sza.tourist.domain.repository.WearableDataLayerRepository
import com.sza.tourist.domain.tourist.WatchHikeInbox
import com.sza.tourist.service.WearTouristHikeReceiver
import dagger.Binds
import dagger.Module
import dagger.Provides
import dagger.hilt.InstallIn
import dagger.hilt.components.SingletonComponent
import javax.inject.Singleton

/**
 * Hilt binding for the phone side of the Wear Data Layer bridge (S0006, S0008).
 *
 * S0008 adds [Gson], which the envelope payloads of the watch pair (Tourist health, weather and the
 * unit-system push) are encoded with.
 */
@Module
@InstallIn(SingletonComponent::class)
abstract class WearModule {

    @Binds
    @Singleton
    abstract fun bindWearableDataLayerRepository(
        impl: WearableDataLayerRepositoryImpl,
    ): WearableDataLayerRepository

    /** S3558: what each of the six watch face buttons is set to (TOURST-0133). */
    @Binds
    @Singleton
    abstract fun bindWearFaceSlotsRepository(
        impl: WearFaceSlotsRepositoryImpl,
    ): WearFaceSlotsRepository

    /** S3557: the clock style picked for the watch face and the watch app (TOURST-0133). */
    @Binds
    @Singleton
    abstract fun bindWearClockStyleRepository(
        impl: WearClockStyleRepositoryImpl,
    ): WearClockStyleRepository

    /** S0066: the watch install offer and the watch face action; both editions carry the bridge. */
    @Binds
    @Singleton
    abstract fun bindWatchFaceInstallRepository(
        impl: WatchFaceInstallRepositoryImpl,
    ): WatchFaceInstallRepository

    /** S4529 / S5265: phone battery remaining-time estimator. */
    @Binds
    @Singleton
    abstract fun bindBatteryRuntimeEstimator(
        impl: DischargeRateBatteryRuntimeEstimator,
    ): BatteryRuntimeEstimator

    /** S5265: phone-side store and refresh request sender for the paired watch's battery telemetry. */
    @Binds
    @Singleton
    abstract fun bindWatchBatteryReportRepository(
        impl: WearWatchBatteryReportRepositoryImpl,
    ): WatchBatteryReportRepository

    /** S3764 / S3990 / S5265: publishes phone battery charge and runtime snapshot to the watch. */
    @Binds
    @Singleton
    abstract fun bindPhoneBatteryReportSender(
        impl: WearPhoneBatteryReportSender,
    ): PhoneBatteryReportSender

    @Binds
    @Singleton
    abstract fun bindTouristSpotSyncPublisher(
        impl: WearTouristSpotSyncPublisher,
    ): TouristSpotSyncPublisher

    @Binds
    @Singleton
    abstract fun bindWatchHikeInbox(
        impl: WearTouristHikeReceiver,
    ): WatchHikeInbox

    @Binds
    @Singleton
    abstract fun bindTouristTileSyncPublisher(
        impl: WearTouristTileSyncPublisher,
    ): TouristTileSyncPublisher

    companion object {

        @Provides
        @Singleton
        fun provideGson(): Gson = Gson()
    }
}

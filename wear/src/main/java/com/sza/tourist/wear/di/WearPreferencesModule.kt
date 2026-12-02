package com.sza.tourist.wear.di

import com.sza.tourist.wear.data.preferences.WearClockStyleStore
import com.sza.tourist.wear.data.preferences.WearFaceSlotsStore
import com.sza.tourist.wear.data.preferences.WearPreferencesRepositoryImpl
import com.sza.tourist.wear.domain.repository.WearClockStyleRepository
import com.sza.tourist.wear.domain.repository.WearFaceSlotsRepository
import com.sza.tourist.wear.domain.repository.WearPreferencesRepository
import dagger.Binds
import dagger.Module
import dagger.hilt.InstallIn
import dagger.hilt.components.SingletonComponent
import javax.inject.Singleton

/**
 * S2655: the settings binding, in its own module.
 *
 * The themed sections and the composite that delegates to them all carry `@Inject` constructors, so Hilt
 * needs only the interface-to-implementation binding and `@Binds` states it without a body.
 *
 * TOURST-0133: also binds the clock-style and face-slot stores of the phone choices. The phone-battery
 * store of FastMediaSorter's module belongs to a surface this product does not carry.
 */
@Module
@InstallIn(SingletonComponent::class)
interface WearPreferencesModule {

    @Binds
    @Singleton
    fun bindWearPreferencesRepository(impl: WearPreferencesRepositoryImpl): WearPreferencesRepository

    @Binds
    @Singleton
    fun bindWearClockStyleRepository(impl: WearClockStyleStore): WearClockStyleRepository

    @Binds
    @Singleton
    fun bindWearFaceSlotsRepository(impl: WearFaceSlotsStore): WearFaceSlotsRepository
}

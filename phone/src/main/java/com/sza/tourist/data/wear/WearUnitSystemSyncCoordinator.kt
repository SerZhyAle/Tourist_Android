package com.sza.tourist.data.wear

import com.sza.tourist.core.di.ApplicationScope
import com.sza.tourist.domain.model.PowerSavingTrigger
import com.sza.tourist.domain.model.UnitSystem
import com.sza.tourist.domain.model.WearSettingsPayload
import com.sza.tourist.domain.repository.SettingsRepository
import com.sza.tourist.domain.usecase.PushWearSettingsUseCase
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.flow.distinctUntilChanged
import kotlinx.coroutines.flow.map
import kotlinx.coroutines.launch
import timber.log.Timber
import java.util.concurrent.atomic.AtomicBoolean
import javax.inject.Inject
import javax.inject.Singleton

/**
 * Keeps the watch's mirrored phone settings equal to the phone's (`unitSystem` for S2731 and
 * `powerSavingTrigger` for S2536), with no companion screen to press a button on.
 *
 * Both fields travel in one [WearSettingsPayload] because `SETTINGS_PUSH` overwrites the Data Item
 * on each push. It pushes when the app starts (the first emission) and on every change of either
 * setting, through the ported [PushWearSettingsUseCase].
 *
 * The push is a Data Item, which the Data Layer delivers to a watch that connects later, so a push made
 * while no watch is reachable is not lost - but the use case refuses to send when no node is connected,
 * as in the source, so such a push is simply retried at the next start or change.
 *
 * New in this product: there is no FastMediaSorter file behind this class, hence no ledger row.
 */
@Singleton
class WearUnitSystemSyncCoordinator @Inject constructor(
    private val settingsRepository: SettingsRepository,
    private val pushWearSettings: PushWearSettingsUseCase,
    @param:ApplicationScope private val scope: CoroutineScope,
) {

    private val started = AtomicBoolean(false)

    /** Idempotent: a second call must not add a second collector. */
    fun start() {
        if (!started.compareAndSet(false, true)) {
            return
        }
        scope.launch {
            settingsRepository.getSettings()
                .map { it.unitSystem to it.powerSavingTrigger }
                .distinctUntilChanged()
                .collect { (system, trigger) -> push(system, trigger) }
        }
    }

    private suspend fun push(system: UnitSystem, trigger: PowerSavingTrigger) {
        val payload = WearSettingsPayload(
            unitSystem = system.name,
            powerSavingTrigger = trigger.name,
        )
        pushWearSettings(payload).fold(
            onSuccess = {
                Timber.d("Watch settings pushed: unitSystem=%s, powerSavingTrigger=%s", system, trigger)
            },
            onFailure = {
                Timber.i("Watch settings not pushed (unitSystem=%s, powerSavingTrigger=%s): %s", system, trigger, it.message)
            },
        )
    }
}

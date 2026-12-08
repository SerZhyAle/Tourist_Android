package com.sza.tourist

import android.app.Application
import com.sza.tourist.core.AppShortcutsManager
import com.sza.tourist.core.di.ApplicationScope
import com.sza.tourist.core.notification.FlashlightShortcutCoordinator
import com.sza.tourist.core.power.PowerStateObserver
import com.sza.tourist.core.theme.ColorThemePrefs
import com.sza.tourist.core.theme.LegacyColorThemeMigration
import com.sza.tourist.core.util.AnimationPolicy
import com.sza.tourist.core.util.UiLanguageCatalog
import com.sza.tourist.data.wear.WearUnitSystemSyncCoordinator
import com.sza.tourist.domain.repository.PhoneBatteryReportSender
import com.sza.tourist.domain.usecase.PushWearClockStyleUseCase
import com.sza.tourist.domain.usecase.PushWearFaceSlotsUseCase
import com.sza.tourist.help.HelpInstaller
import dagger.hilt.android.HiltAndroidApp
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.launch
import timber.log.Timber
import javax.inject.Inject

/**
 * Wires DI and plants the logging tree. Debug builds log through Timber's DebugTree; release builds
 * plant nothing, so the ported classes' log calls compile out to no-ops.
 */
@HiltAndroidApp
class TouristApplication : Application() {

    @Inject
    lateinit var flashlightShortcutCoordinator: FlashlightShortcutCoordinator

    @Inject
    lateinit var wearUnitSystemSyncCoordinator: WearUnitSystemSyncCoordinator

    // TOURST-0133: the watch face's six button choices and its clock style are state the watch keeps; each
    // publisher puts a Data Item at start and on every change, and the Data Layer delivers it on reconnect.
    @Inject
    lateinit var pushWearFaceSlots: PushWearFaceSlotsUseCase

    @Inject
    lateinit var pushWearClockStyle: PushWearClockStyleUseCase

    @Inject
    lateinit var phoneBatteryReportSender: PhoneBatteryReportSender

    @Inject
    lateinit var appShortcutsManager: AppShortcutsManager

    @Inject
    lateinit var powerStateObserver: PowerStateObserver

    @Inject
    @ApplicationScope
    lateinit var applicationScope: CoroutineScope

    override fun onCreate() {
        super.onCreate()
        if (BuildConfig.DEBUG) {
            Timber.plant(Timber.DebugTree())
        }
        LegacyColorThemeMigration.migrateIfNeeded(this)
        ColorThemePrefs.applySavedMode(this)
        UiLanguageCatalog.ensureInitialized(this)
        registerActivityLifecycleCallbacks(powerStateObserver)
        applicationScope.launch {
            powerStateObserver.decision.collect { decision -> AnimationPolicy.update(decision) }
        }
        // The shade shortcut for the camera flashlight follows one setting, and this is where its
        // collector starts. Idempotent, and the collector itself reads the store off the main thread.
        flashlightShortcutCoordinator.start()
        // The paired watch reads its measurement system and power-saving trigger from the phone
        // (S0008, S2536); this collector pushes them at start and on every change. Idempotent.
        wearUnitSystemSyncCoordinator.start()
        // The watch face buttons and the clock style chosen in Settings (S3558, S3557, TOURST-0133).
        pushWearFaceSlots.observeAndPush(applicationScope)
        pushWearClockStyle.observeAndPush(applicationScope)
        phoneBatteryReportSender.observeAndPush(applicationScope)
        // Dynamic launcher shortcuts for the kit programs (S1925, TOURST-0134); fire-and-forget off main thread.
        appShortcutsManager.requestRefresh()
        // F1 for every screen and dialog, from the one help map (S0014); no screen carries help code itself.
        HelpInstaller.install(this)
    }
}

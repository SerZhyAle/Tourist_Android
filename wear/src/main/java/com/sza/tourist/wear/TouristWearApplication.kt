package com.sza.tourist.wear

import android.app.Application
import com.sza.tourist.wear.data.power.WearPowerStateObserver
import com.sza.tourist.wear.domain.usecase.RequestWearComplicationRefreshUseCase
import dagger.Lazy
import dagger.hilt.android.HiltAndroidApp
import kotlinx.coroutines.CoroutineExceptionHandler
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.launch
import timber.log.Timber
import javax.inject.Inject

/**
 * The watch application: it wires DI, plants the debug log tree, and heals dropped complication
 * tap actions on cold start (S4939).
 *
 * Trimmed from FastMediaSorter's application class: the log buffer behind "send logs", the voice-note
 * drain, the exchange runtime, the locale restore, the heart-rate session observer and
 * the foreground-window holder belong to surfaces this product does not carry.
 */
@HiltAndroidApp
class TouristWearApplication : Application() {

    /** Not `Lazy`: it must count the first started activity, and registering it is its whole cost. */
    @Inject lateinit var powerStateObserver: WearPowerStateObserver

    /** Lazy, so nothing is built for it on the main thread during process start. */
    @Inject lateinit var requestComplicationRefresh: Lazy<RequestWearComplicationRefreshUseCase>

    private val applicationScope = CoroutineScope(
        SupervisorJob() + Dispatchers.IO + CoroutineExceptionHandler { _, error ->
            Timber.e(error, "TouristWearApplication: start-up work failed")
        }
    )

    override fun onCreate() {
        super.onCreate()

        // Debug builds log everything; release builds plant nothing, so no log line leaves the process.
        if (BuildConfig.DEBUG) {
            Timber.plant(Timber.DebugTree())
        }

        registerActivityLifecycleCallbacks(powerStateObserver)

        // S4939: a complication whose tap record the system dropped heals at the next process start.
        applicationScope.launch { requestComplicationRefresh.get().restoreDroppedTapActions() }

        Timber.d("Tourist Wear OS app started")
    }
}

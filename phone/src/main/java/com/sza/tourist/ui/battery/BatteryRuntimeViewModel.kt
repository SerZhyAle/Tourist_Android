package com.sza.tourist.ui.battery

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import com.sza.tourist.domain.model.WatchBatteryReport
import com.sza.tourist.domain.model.devicestatus.BatteryRuntimeSnapshot
import com.sza.tourist.domain.repository.WatchBatteryReportRepository
import com.sza.tourist.domain.usecase.devicestatus.ReadBatteryRuntimeSnapshotUseCase
import dagger.hilt.android.lifecycle.HiltViewModel
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.launch
import javax.inject.Inject

/**
 * S5265: UI state consumed by [BatteryRuntimeDialogFragment].
 */
data class BatteryRuntimeUiState(
    val phone: BatteryRuntimeSnapshot? = null,
    val watch: WatchBatteryReport? = null,
    val showWatchSection: Boolean = true,
    val isWatchStale: Boolean = false,
    val nowMs: Long = System.currentTimeMillis(),
    val isRefreshing: Boolean = false
)

/**
 * S5265: drives the phone battery drain and remaining-time dialog, polling local telemetry
 * every 10 s while open and requesting fresh telemetry from the paired Wear OS watch.
 *
 * Adapted for Tourist: both variants carry the Wear Data Layer bridge, so the watch card is always
 * shown without flavor or companion-toggle gating.
 */
@HiltViewModel
class BatteryRuntimeViewModel @Inject constructor(
    private val readBatteryRuntimeSnapshot: ReadBatteryRuntimeSnapshotUseCase,
    private val watchBatteryReportRepository: WatchBatteryReportRepository
) : ViewModel() {

    private val localSnapshot = MutableStateFlow<BatteryRuntimeSnapshot?>(null)
    private val refreshing = MutableStateFlow(false)

    val uiState: StateFlow<BatteryRuntimeUiState> = combine(
        localSnapshot,
        watchBatteryReportRepository.report,
        refreshing
    ) { phone, watch, isRefreshing ->
        val nowMs = System.currentTimeMillis()
        val isStale = watch != null && (nowMs - watch.timestampMs) >= WatchBatteryReportRepository.STALE_AFTER_MS
        BatteryRuntimeUiState(
            phone = phone,
            watch = watch,
            showWatchSection = true,
            isWatchStale = isStale,
            nowMs = nowMs,
            isRefreshing = isRefreshing
        )
    }.stateIn(
        scope = viewModelScope,
        started = SharingStarted.WhileSubscribed(STOP_TIMEOUT_MS),
        initialValue = BatteryRuntimeUiState(showWatchSection = true)
    )

    init {
        viewModelScope.launch {
            watchBatteryReportRepository.requestWatchBatteryRefresh()
            while (true) {
                localSnapshot.value = readBatteryRuntimeSnapshot()
                delay(POLL_INTERVAL_MS)
            }
        }
    }

    /** Refreshes local battery readings and requests an immediate update from the paired watch. */
    fun refresh() {
        viewModelScope.launch {
            refreshing.value = true
            try {
                localSnapshot.value = readBatteryRuntimeSnapshot()
                watchBatteryReportRepository.requestWatchBatteryRefresh()
            } finally {
                refreshing.value = false
            }
        }
    }

    companion object {
        private const val POLL_INTERVAL_MS = 10_000L
        private const val STOP_TIMEOUT_MS = 5_000L
    }
}

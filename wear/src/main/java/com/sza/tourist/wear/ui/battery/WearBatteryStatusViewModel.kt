package com.sza.tourist.wear.ui.battery

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import com.sza.tourist.wear.data.wear.WatchBatteryReportSender
import com.sza.tourist.wear.domain.repository.WearPhoneBatteryRepository
import com.sza.tourist.wear.domain.usecase.ReadWatchBatteryRuntimeUseCase
import com.sza.tourist.wear.domain.usecase.WatchBatteryRuntimeSnapshot
import dagger.hilt.android.lifecycle.HiltViewModel
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.launch
import javax.inject.Inject

/**
 * S5265: loads local watch battery runtime metrics on demand, publishes them to the phone, and
 * requests a fresh paired-phone report while observing cached phone telemetry.
 */
@HiltViewModel
class WearBatteryStatusViewModel @Inject constructor(
    private val readWatchBatteryRuntime: ReadWatchBatteryRuntimeUseCase,
    private val watchBatteryReportSender: WatchBatteryReportSender,
    phoneBatteryRepository: WearPhoneBatteryRepository
) : ViewModel() {

    private val watchState = MutableStateFlow<WatchBatteryRuntimeSnapshot?>(null)
    private val refreshingState = MutableStateFlow(false)

    val uiState: StateFlow<WearBatteryStatusUiState> = combine(
        watchState,
        phoneBatteryRepository.report,
        refreshingState
    ) { watch, phone, refreshing ->
        WearBatteryStatusUiState(watch = watch, phone = phone, refreshing = refreshing)
    }.stateIn(viewModelScope, SharingStarted.WhileSubscribed(STOP_TIMEOUT_MS), WearBatteryStatusUiState())

    init {
        refresh()
    }

    fun refresh() {
        if (refreshingState.value) return
        refreshingState.value = true
        viewModelScope.launch {
            try {
                watchState.value = readWatchBatteryRuntime()
                watchBatteryReportSender.pushNow()
                watchBatteryReportSender.requestPhoneBatteryRefresh()
            } finally {
                refreshingState.value = false
            }
        }
    }

    private companion object {
        const val STOP_TIMEOUT_MS = 5_000L
    }
}

package com.sza.tourist.ui.settings

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import com.sza.tourist.domain.model.WearClockPalette
import com.sza.tourist.domain.model.WearClockStyleChoice
import com.sza.tourist.domain.model.WearClockTypeface
import com.sza.tourist.domain.model.WearFaceSlot
import com.sza.tourist.domain.model.WearFaceSlotAssignment
import com.sza.tourist.domain.model.WearFaceSlotOption
import com.sza.tourist.domain.usecase.ObserveWearClockStyleUseCase
import com.sza.tourist.domain.usecase.ObserveWearFaceSlotsUseCase
import com.sza.tourist.domain.usecase.SetWearClockStyleUseCase
import com.sza.tourist.domain.usecase.SetWearFaceSlotUseCase
import dagger.hilt.android.lifecycle.HiltViewModel
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.launch
import javax.inject.Inject

/**
 * S3558 / TOURST-0133: the Settings card of the watch face - the six button zones and the clock style.
 *
 * Its own view model rather than more of [SettingsViewModel], whose store is the app's settings: these two
 * records are read only by this card and by the watch publishers, which follow them on their own.
 */
@HiltViewModel
class WearFaceSettingsViewModel @Inject constructor(
    observeWearFaceSlots: ObserveWearFaceSlotsUseCase,
    private val setWearFaceSlot: SetWearFaceSlotUseCase,
    observeWearClockStyle: ObserveWearClockStyleUseCase,
    private val setWearClockStyle: SetWearClockStyleUseCase,
) : ViewModel() {

    val assignment: StateFlow<WearFaceSlotAssignment> = observeWearFaceSlots()
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(STOP_TIMEOUT_MS), WearFaceSlotAssignment.DEFAULT)

    val clockStyle: StateFlow<WearClockStyleChoice> = observeWearClockStyle()
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(STOP_TIMEOUT_MS), WearClockStyleChoice.DEFAULT)

    fun select(slot: WearFaceSlot, option: WearFaceSlotOption) {
        viewModelScope.launch { setWearFaceSlot(slot, option) }
    }

    fun setTypeface(typeface: WearClockTypeface) {
        viewModelScope.launch { setWearClockStyle.setTypeface(typeface) }
    }

    fun setSecondsVisible(visible: Boolean) {
        viewModelScope.launch { setWearClockStyle.setSecondsVisible(visible) }
    }

    fun setPalette(palette: WearClockPalette) {
        viewModelScope.launch { setWearClockStyle.setPalette(palette) }
    }

    private companion object {
        const val STOP_TIMEOUT_MS = 5_000L
    }
}

package com.sza.tourist.wear.ui.apps

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import com.sza.tourist.wear.domain.capability.WearRestrictedCapabilities
import com.sza.tourist.wear.domain.catalog.WearAppCatalog
import com.sza.tourist.wear.domain.model.WearApp
import com.sza.tourist.wear.domain.model.WearAppId
import com.sza.tourist.wear.domain.repository.WearPreferencesRepository
import dagger.hilt.android.lifecycle.HiltViewModel
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.stateIn
import javax.inject.Inject

private const val SUBSCRIPTION_TIMEOUT_MS = 5_000L

/**
 * Hands the program list, the last opened kit program (S3116) and the watch view mode (TOURST-0131)
 * to the Apps screen.
 *
 * The program set itself is fixed at build time, while the last opened program is observed from
 * [WearPreferencesRepository.lastUsedApp] and resolved against the same catalog so a program
 * withheld from this build never appears.
 */
@HiltViewModel
class AppsViewModel @Inject constructor(
    capabilities: WearRestrictedCapabilities,
    preferencesRepository: WearPreferencesRepository
) : ViewModel() {

    private val catalogApps = WearAppCatalog.apps(capabilities)

    val uiState: StateFlow<AppsUiState> = combine(
        preferencesRepository.lastUsedApp,
        preferencesRepository.viewMode
    ) { stored, viewMode ->
        AppsUiState(
            apps = catalogApps,
            lastUsedApp = availableApp(stored),
            viewMode = viewMode
        )
    }.stateIn(
        scope = viewModelScope,
        started = SharingStarted.WhileSubscribed(SUBSCRIPTION_TIMEOUT_MS),
        initialValue = AppsUiState(apps = catalogApps)
    )

    /**
     * S3116: the program record behind a stored id, or null when this build does not offer it.
     *
     * Read out of the very catalog this screen draws, so a program withheld from this flavor has no
     * record to be found and never appears on the home list.
     */
    private fun availableApp(id: WearAppId?): WearApp? =
        id?.let { stored -> catalogApps.firstOrNull { it.id == stored } }
}

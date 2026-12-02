package com.sza.tourist.wear.ui.apps

import com.sza.tourist.wear.domain.model.WearApp
import com.sza.tourist.wear.domain.model.WearViewMode

/**
 * What the Apps screen draws: the already-filtered, already-ordered programs and the last opened
 * kit program (S3116), or null before any program has been opened.
 */
data class AppsUiState(
    val apps: List<WearApp> = emptyList(),
    val lastUsedApp: WearApp? = null,
    val viewMode: WearViewMode = WearViewMode.LIST
)

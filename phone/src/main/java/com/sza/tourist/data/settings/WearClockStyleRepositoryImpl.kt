package com.sza.tourist.data.settings

import android.content.Context
import androidx.datastore.core.handlers.ReplaceFileCorruptionHandler
import androidx.datastore.preferences.core.Preferences
import androidx.datastore.preferences.core.booleanPreferencesKey
import androidx.datastore.preferences.core.edit
import androidx.datastore.preferences.core.emptyPreferences
import androidx.datastore.preferences.core.stringPreferencesKey
import androidx.datastore.preferences.preferencesDataStore
import com.sza.tourist.domain.model.WearClockPalette
import com.sza.tourist.domain.model.WearClockStyleChoice
import com.sza.tourist.domain.model.WearClockTypeface
import com.sza.tourist.domain.repository.WearClockStyleRepository
import dagger.hilt.android.qualifiers.ApplicationContext
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.distinctUntilChanged
import kotlinx.coroutines.flow.map
import javax.inject.Inject
import javax.inject.Singleton

/**
 * S3557 / TOURST-0133: the clock style in its own DataStore file for [WearFaceSlotsRepositoryImpl]'s reason -
 * only the settings picker and the watch publisher read it.
 *
 * Stored as the wire names, so a typeface or palette this build no longer knows reads as the default instead
 * of failing the whole flow.
 */
private val Context.wearClockStyleDataStore by preferencesDataStore(
    name = "wear_clock_style",
    corruptionHandler = ReplaceFileCorruptionHandler { emptyPreferences() },
)

@Singleton
class WearClockStyleRepositoryImpl @Inject constructor(
    @ApplicationContext private val context: Context,
) : WearClockStyleRepository {

    override fun observe(): Flow<WearClockStyleChoice> = context.wearClockStyleDataStore.data
        .map { prefs -> prefs.toChoice() }
        .distinctUntilChanged()

    override suspend fun update(transform: (WearClockStyleChoice) -> WearClockStyleChoice) {
        context.wearClockStyleDataStore.edit { prefs ->
            val next = transform(prefs.toChoice())
            prefs[TYPEFACE_KEY] = next.typeface.wireName
            prefs[SECONDS_KEY] = next.secondsVisible
            prefs[PALETTE_KEY] = next.palette.name
        }
    }

    private fun Preferences.toChoice() = WearClockStyleChoice(
        typeface = WearClockTypeface.fromWireNameOrDefault(this[TYPEFACE_KEY]),
        secondsVisible = this[SECONDS_KEY] ?: WearClockStyleChoice.DEFAULT.secondsVisible,
        palette = WearClockPalette.fromNameOrDefault(this[PALETTE_KEY]),
    )

    private companion object {
        val TYPEFACE_KEY = stringPreferencesKey("typeface")
        val SECONDS_KEY = booleanPreferencesKey("seconds_visible")
        val PALETTE_KEY = stringPreferencesKey("palette")
    }
}

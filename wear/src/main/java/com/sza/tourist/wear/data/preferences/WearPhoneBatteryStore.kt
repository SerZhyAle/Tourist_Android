package com.sza.tourist.wear.data.preferences

import android.content.Context
import androidx.datastore.core.DataStore
import androidx.datastore.core.handlers.ReplaceFileCorruptionHandler
import androidx.datastore.preferences.core.Preferences
import androidx.datastore.preferences.core.edit
import androidx.datastore.preferences.core.emptyPreferences
import androidx.datastore.preferences.core.stringPreferencesKey
import androidx.datastore.preferences.preferencesDataStore
import com.sza.tourist.wear.data.wear.PhoneBatteryReportCodec
import com.sza.tourist.wear.domain.model.PhoneBatteryReport
import com.sza.tourist.wear.domain.repository.WearPhoneBatteryRepository
import dagger.hilt.android.qualifiers.ApplicationContext
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.distinctUntilChanged
import kotlinx.coroutines.flow.map
import javax.inject.Inject
import javax.inject.Singleton

private val Context.phoneBatteryDataStore: DataStore<Preferences> by
    preferencesDataStore(
        name = "wear_phone_battery",
        corruptionHandler = ReplaceFileCorruptionHandler { emptyPreferences() },
    )

/**
 * S3764 / S3990: DataStore-backed watch-side store for the paired phone's latest battery report.
 */
@Singleton
class WearPhoneBatteryStore @Inject constructor(
    @ApplicationContext private val context: Context
) : WearPhoneBatteryRepository {

    override val report: Flow<PhoneBatteryReport?> = context.phoneBatteryDataStore.data
        .map { prefs -> prefs[REPORT_KEY]?.let { PhoneBatteryReportCodec.decode(it) } }
        .distinctUntilChanged()

    override suspend fun save(report: PhoneBatteryReport) {
        context.phoneBatteryDataStore.edit { prefs ->
            prefs[REPORT_KEY] = PhoneBatteryReportCodec.encode(report)
        }
    }

    private companion object {
        val REPORT_KEY = stringPreferencesKey("phone_battery_json")
    }
}

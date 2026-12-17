package com.sza.tourist.wear.data.preferences

import androidx.datastore.preferences.core.booleanPreferencesKey
import androidx.datastore.preferences.core.intPreferencesKey
import androidx.datastore.preferences.core.stringPreferencesKey

/**
 * Every key of the `wear_settings` store.
 *
 * S2655: moved out of `WearPreferencesRepositoryImpl` when the settings were split by theme - a key
 * set nested in one section would make the other sections depend on that section rather than on the keys.
 *
 * Trimmed to the kit: the key names are FastMediaSorter's own, so a stored value reads the same on both
 * products; the keys of the media, playback, browse, document and settings-sync sections are not part of
 * this product.
 */
internal object WearPreferenceKeys {

    /** S1949 / TOURST-0131: view mode of the watch program list and settings grid. */
    val VIEW_MODE = stringPreferencesKey("wear_view_mode")

    /** S2095 / TOURST-0131: hold the watch screen awake across every screen while enabled. */
    val KEEP_SCREEN_AWAKE = booleanPreferencesKey("wear_keep_screen_awake")

    /** S4102 / TOURST-0131: watch screen auto-rotation switch; default false. */
    val AUTO_ROTATION_ENABLED = booleanPreferencesKey("wear_auto_rotation_enabled")

    /** S3186 / TOURST-0131: whether the first-run welcome and permission walk has completed. */
    val ONBOARDING_COMPLETED = booleanPreferencesKey("wear_onboarding_completed")

    /** S2731: the measurement system the phone pushed; metric when absent. */
    val WEAR_UNIT_SYSTEM = stringPreferencesKey("wear_unit_system")

    /** S2000 / S3362: the watch backdrop mode; absent falls back to `WearAppearanceDefaults`. */
    val BACKGROUND_MODE = stringPreferencesKey("wear_background_mode")

    /** S2522 / TOURST-0139: the colour scheme the watch interface is drawn in; absent resolves to `WearColorScheme.DEFAULT`. */
    val COLOR_SCHEME = stringPreferencesKey("wear_color_scheme")

    /** S2250 / TOURST-0140: disable decorative animations across the Wear OS app. */
    val WEAR_DISABLE_ANIMATIONS = booleanPreferencesKey("wear_disable_animations")

    /** S2536 / TOURST-0140: battery threshold at which the watch enters power saving on its own. */
    val WEAR_POWER_SAVING_TRIGGER = stringPreferencesKey("wear_power_saving_trigger")

    /**
     * S2825: the stopwatch's durable fields - how many participants the screen splits into, and the text
     * of the last finished measurement.
     *
     * S3555 adds the measurement itself. S2825 left it out because its monotonic start instant does not
     * survive a reboot; the stored snapshot carries the wall clock and the boot count beside it, which is
     * what lets `WearStopwatchSnapshot` carry a running start across a reboot instead of promising a
     * continuity the clock cannot keep. It is needed at all because the ongoing-activity indicator outlives
     * the process, and must never reopen a reset stopwatch.
     */
    val STOPWATCH_PARTICIPANT_COUNT = intPreferencesKey("wear_stopwatch_participant_count")
    val STOPWATCH_LAST_RESULT = stringPreferencesKey("wear_stopwatch_last_result")
    val STOPWATCH_SESSION = stringPreferencesKey("wear_stopwatch_session")

    /** S4146: the Tourist trip and its pressure samples, opaque to the store. */
    val TOURIST_TRIP = stringPreferencesKey("wear_tourist_trip")

    /** FMSAND-5669 / TOURST-0190: the last Tourist position and passive pressure samples, opaque to the store. */
    val HIKING_SNAPSHOT = stringPreferencesKey("wear_hiking_snapshot")

    /** S3116: the last opened kit program id on this watch; absent before any program is opened. */
    val LAST_USED_APP = stringPreferencesKey("wear_last_used_app")
}

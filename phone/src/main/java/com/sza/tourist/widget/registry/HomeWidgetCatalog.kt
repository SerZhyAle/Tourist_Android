package com.sza.tourist.widget.registry

import android.appwidget.AppWidgetManager
import android.content.Context
import com.sza.tourist.R
import com.sza.tourist.widget.FrontFlashlightWidgetProvider
import com.sza.tourist.widget.StopwatchWidgetProvider
import com.sza.tourist.widget.TouristInfoWidgetProvider
import com.sza.tourist.widget.WaterFlashlightWidgetProvider
import dagger.hilt.android.qualifiers.ApplicationContext
import javax.inject.Inject
import javax.inject.Singleton

/**
 * Single source of truth for the in-app "Add widget to home screen" picker.
 *
 * Lists the four kit widgets in FastMediaSorter's SubProgramCatalog order, filtered against
 * providers physically present in this build's merged manifest ([AppWidgetManager.getInstalledProviders]).
 */
@Singleton
class HomeWidgetCatalog @Inject constructor(
    @param:ApplicationContext private val context: Context,
) {

    /** Every catalog entry in FastMediaSorter's SubProgramCatalog order. */
    fun entries(): List<HomeWidgetEntry> = allEntries

    /**
     * Widgets pinnable in this build right now: present in the merged manifest.
     */
    fun availableEntries(): List<HomeWidgetEntry> {
        val packageName = context.packageName
        val installed = AppWidgetManager.getInstance(context).installedProviders
            .filter { it.provider.packageName == packageName }
            .map { it.provider.className }
            .toSet()
        return allEntries.filter { entry -> entry.providerClass.name in installed }
    }

    internal companion object {
        val allEntries: List<HomeWidgetEntry> = listOf(
            HomeWidgetEntry(
                providerClass = TouristInfoWidgetProvider::class.java,
                gadgetKey = "tourist_info",
                labelRes = R.string.widget_tourist_label,
                iconRes = R.drawable.ic_compass,
                descriptionRes = R.string.widget_tourist_description,
            ),
            HomeWidgetEntry(
                providerClass = FrontFlashlightWidgetProvider::class.java,
                gadgetKey = "front_flashlight",
                labelRes = R.string.widget_front_flashlight_label,
                iconRes = R.drawable.ic_widget_front_flashlight_accent,
                descriptionRes = R.string.widget_front_flashlight_description,
            ),
            HomeWidgetEntry(
                providerClass = WaterFlashlightWidgetProvider::class.java,
                gadgetKey = "water_flashlight",
                labelRes = R.string.widget_water_flashlight_label,
                iconRes = R.drawable.ic_widget_water_flashlight_accent,
                descriptionRes = R.string.widget_water_flashlight_description,
            ),
            HomeWidgetEntry(
                providerClass = StopwatchWidgetProvider::class.java,
                gadgetKey = "stopwatch",
                labelRes = R.string.widget_stopwatch_label,
                iconRes = R.drawable.ic_widget_stopwatch_accent,
                descriptionRes = R.string.widget_stopwatch_description,
            ),
        )
    }
}

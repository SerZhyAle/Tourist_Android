package com.sza.tourist.widget.registry

import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import androidx.annotation.DrawableRes
import androidx.annotation.StringRes

/**
 * One pinnable home-screen widget offered by the in-app widget picker.
 *
 * Availability is decided by installed-provider lookup (manifest gating) in [HomeWidgetCatalog].
 */
data class HomeWidgetEntry(
    val providerClass: Class<out AppWidgetProvider>,
    val gadgetKey: String,
    @param:StringRes val labelRes: Int,
    @param:DrawableRes val iconRes: Int,
    @param:StringRes val descriptionRes: Int,
) {
    fun component(context: Context): ComponentName = ComponentName(context, providerClass)
}

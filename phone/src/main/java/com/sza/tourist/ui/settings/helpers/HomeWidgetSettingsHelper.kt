package com.sza.tourist.ui.settings.helpers

import android.graphics.drawable.Drawable
import android.view.View
import android.view.ViewGroup
import android.widget.ArrayAdapter
import android.widget.TextView
import android.widget.Toast
import androidx.appcompat.app.AppCompatActivity
import androidx.core.content.ContextCompat
import androidx.core.graphics.drawable.DrawableCompat
import com.google.android.material.button.MaterialButton
import com.google.android.material.dialog.MaterialAlertDialogBuilder
import com.sza.tourist.R
import com.sza.tourist.util.showBoundToHost
import com.sza.tourist.widget.registry.HomeWidgetAccent
import com.sza.tourist.widget.registry.HomeWidgetCatalog
import com.sza.tourist.widget.registry.HomeWidgetEntry
import com.sza.tourist.widget.registry.HomeWidgetPinner
import kotlin.math.roundToInt

/**
 * Settings manager for the "Add widget to home screen" action (ported from FastMediaSorter in TOURST-0134).
 *
 * Opens an availability-filtered picker of pinnable widgets ([HomeWidgetCatalog.availableEntries])
 * and pins the chosen one through the system flow ([HomeWidgetPinner]), with an explicit
 * unsupported-launcher fallback toast.
 */
class HomeWidgetSettingsHelper(
    private val button: MaterialButton,
    private val activity: AppCompatActivity,
    private val catalog: HomeWidgetCatalog,
    private val pinner: HomeWidgetPinner,
) {

    fun setup() {
        button.setOnClickListener { onAddWidgetClicked() }
    }

    private fun onAddWidgetClicked() {
        if (!pinner.isSupported()) {
            Toast.makeText(activity, R.string.widget_pin_not_supported, Toast.LENGTH_SHORT).show()
            return
        }
        val entries = catalog.availableEntries()
        if (entries.isEmpty()) {
            Toast.makeText(activity, R.string.widget_none_available, Toast.LENGTH_SHORT).show()
            return
        }
        showPickerDialog(entries)
    }

    private fun showPickerDialog(entries: List<HomeWidgetEntry>) {
        val density = activity.resources.displayMetrics.density
        val iconSize = (ICON_SIZE_DP * density).roundToInt()
        val iconPadding = (ICON_PADDING_DP * density).roundToInt()
        val adapter = object : ArrayAdapter<HomeWidgetEntry>(
            activity,
            android.R.layout.select_dialog_item,
            entries,
        ) {
            override fun getView(position: Int, convertView: View?, parent: ViewGroup): View {
                val view = super.getView(position, convertView, parent) as TextView
                val item = entries[position]
                view.setText(item.labelRes)
                val icon = resolveIcon(item)?.apply { setBounds(0, 0, iconSize, iconSize) }
                view.setCompoundDrawablesRelative(icon, null, null, null)
                view.compoundDrawablePadding = iconPadding
                return view
            }
        }
        MaterialAlertDialogBuilder(activity)
            .setTitle(R.string.widget_picker_dialog_title)
            .setAdapter(adapter) { _, which ->
                val entry = entries.getOrNull(which) ?: return@setAdapter
                val requested = pinner.requestPin(entry.component(activity), null)
                if (!requested) {
                    Toast.makeText(
                        activity,
                        R.string.widget_pin_not_supported,
                        Toast.LENGTH_SHORT,
                    ).show()
                }
            }
            .setNegativeButton(R.string.cancel, null)
            .showBoundToHost(activity)
    }

    private fun resolveIcon(item: HomeWidgetEntry): Drawable? {
        val drawable = ContextCompat.getDrawable(activity, item.iconRes)
        val accentRes = HomeWidgetAccent.accentResFor(item.gadgetKey)
        return if (drawable == null || accentRes == null) {
            drawable
        } else {
            // mutate() first: getDrawable shares constantState across callers, so tinting without
            // mutating would recolour the glyph everywhere else in the app.
            drawable.mutate().apply {
                DrawableCompat.setTint(this, ContextCompat.getColor(activity, accentRes))
            }
        }
    }

    private companion object {
        const val ICON_SIZE_DP = 24f
        const val ICON_PADDING_DP = 16f
    }
}

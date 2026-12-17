package com.sza.tourist.ui.settings

import android.content.res.ColorStateList
import android.graphics.Typeface
import android.util.TypedValue
import android.view.Gravity
import android.view.View
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import androidx.annotation.DrawableRes
import androidx.annotation.StringRes
import androidx.appcompat.app.AlertDialog
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.lifecycleScope
import androidx.lifecycle.repeatOnLifecycle
import com.google.android.material.color.MaterialColors
import com.google.android.material.dialog.MaterialAlertDialogBuilder
import com.sza.tourist.R
import com.sza.tourist.domain.model.WearClockPalette
import com.sza.tourist.domain.model.WearClockStyleChoice
import com.sza.tourist.domain.model.WearClockTypeface
import com.sza.tourist.domain.model.WearFaceSlot
import com.sza.tourist.domain.model.WearFaceSlotAssignment
import com.sza.tourist.domain.model.WearFaceSlotOption
import com.sza.tourist.domain.model.WearFaceSlotOptionGroup
import com.sza.tourist.ui.battery.BatteryRuntimeDialogFragment
import com.sza.tourist.ui.common.widget.SettingsDropdownRow
import com.sza.tourist.ui.common.widget.SettingsSelectionRow
import com.sza.tourist.ui.common.widget.SettingsToggleRow
import com.sza.tourist.util.showBoundToHost
import kotlinx.coroutines.launch

/**
 * S3558 / TOURST-0133: the body of the Settings "Watch face" card - the six button zones around the dial, each
 * pointed at a kit program, a system value, screen off or nothing, and the clock style (typeface, seconds and
 * wave palette) the face and the watch app repeat.
 *
 * FastMediaSorter draws this in its Wear companion window (`WearFaceSlotsGroup`) as a Compose picker; this
 * product's settings are Views, so the rows are [SettingsSelectionRow]s and the picker is a sectioned dialog
 * with the same anatomy: group headers, an icon, the option's name and what it does on the watch, and a check
 * on the active choice. Nothing is written here beyond the two records of [WearFaceSettingsViewModel]; the
 * watch publishers follow them on their own, so a choice made while the watch is away is delivered on reconnect.
 */
internal class WatchFaceSettingsSection(
    private val host: SettingsActivity,
    private val model: WearFaceSettingsViewModel,
) {
    private val zoneRows = linkedMapOf<WearFaceSlot, SettingsSelectionRow>()
    private lateinit var font: SettingsDropdownRow
    private lateinit var seconds: SettingsToggleRow
    private lateinit var palette: SettingsDropdownRow
    private var picker: AlertDialog? = null

    /** Builds the rows into [group] and keeps them equal to the two records for as long as the page is shown. */
    fun build(group: LinearLayout) {
        group.addView(text(host.getString(R.string.settings_watch_face_overview), R.id.settings_watch_face_overview))
        WearFaceSlot.DISPLAY_ORDER.forEach { slot ->
            val row = SettingsSelectionRow(host).apply {
                id = zoneRowId(slot)
                setTitle(slot.labelRes())
                setNavigationMode(true)
                setOnRowClickListener { pick(slot) }
            }
            zoneRows[slot] = row
            group.addView(row)
        }
        group.addView(text(host.getString(R.string.settings_watch_face_clock_style_title), R.id.settings_watch_clock_style_title).apply {
            setTextAppearance(com.google.android.material.R.style.TextAppearance_Material3_TitleSmall)
            setPadding(0, dp(16), 0, dp(4))
            androidx.core.view.ViewCompat.setAccessibilityHeading(this, true)
        })
        font = dropdown(
            R.id.settings_watch_clock_font,
            R.string.settings_watch_face_font,
            WearClockTypeface.entries.map { host.getString(it.labelRes()) },
        ) { position -> WearClockTypeface.entries.getOrNull(position)?.let(model::setTypeface) }
        group.addView(font)
        seconds = SettingsToggleRow(host).apply {
            id = R.id.settings_watch_clock_seconds
            setTitle(R.string.settings_watch_face_seconds)
            setSubtitle(R.string.settings_watch_face_seconds_desc)
            setOnCheckedChangeListener(model::setSecondsVisible)
        }
        group.addView(seconds)
        palette = dropdown(
            R.id.settings_watch_clock_palette,
            R.string.settings_watch_face_palette,
            WearClockPalette.entries.map { host.getString(it.labelRes()) },
        ) { position -> WearClockPalette.entries.getOrNull(position)?.let(model::setPalette) }
        group.addView(palette)
        group.addView(SettingsSelectionRow(host).apply {
            id = R.id.settings_watch_battery_runtime
            setIcon(R.drawable.ic_battery)
            setTitle(R.string.battery_runtime_companion_action)
            setSubtitle(R.string.battery_runtime_companion_hint)
            setNavigationMode(true)
            setOnRowClickListener { BatteryRuntimeDialogFragment.show(host.supportFragmentManager) }
        })

        bindZones(model.assignment.value)
        bindStyle(model.clockStyle.value)
        host.lifecycleScope.launch {
            host.repeatOnLifecycle(Lifecycle.State.STARTED) {
                launch { model.assignment.collect(::bindZones) }
                launch { model.clockStyle.collect(::bindStyle) }
            }
        }
    }

    private fun bindZones(assignment: WearFaceSlotAssignment) {
        zoneRows.forEach { (slot, row) ->
            val option = assignment.optionFor(slot)
            row.setIcon(option.iconRes())
            row.setSubtitle(host.getString(option.labelRes()) + "\n" + host.getString(option.behaviorRes()))
        }
    }

    private fun bindStyle(style: WearClockStyleChoice) {
        if (!::font.isInitialized) return
        font.setSelection(style.typeface.ordinal)
        seconds.setCheckedSilently(style.secondsVisible)
        palette.setSelection(style.palette.ordinal)
    }

    /** The sectioned picker of one zone: picking an option writes it and closes the dialog. */
    private fun pick(slot: WearFaceSlot) {
        if (picker?.isShowing == true) return
        val selected = model.assignment.value.optionFor(slot)
        val body = LinearLayout(host).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(16), dp(8), dp(16), dp(8))
        }
        WearFaceSlotOptionGroup.entries.forEach { group ->
            val options = WearFaceSlotOption.entries.filter { it.group == group }
            if (options.isEmpty()) return@forEach
            body.addView(sectionHeader(group.labelRes()))
            options.forEach { option ->
                body.addView(optionRow(option, option == selected) {
                    model.select(slot, option)
                    picker?.dismiss()
                })
            }
        }
        val scroll = ScrollView(host).apply {
            id = R.id.settings_watch_zone_picker
            addView(body)
        }
        picker = MaterialAlertDialogBuilder(host)
            .setTitle(slot.labelRes())
            .setView(scroll)
            .setNegativeButton(R.string.cancel, null)
            .showBoundToHost(host)
        // The list opens on the active row, as FastMediaSorter's picker does.
        scroll.post { scroll.findViewWithTag<View>(selected.name)?.let { scroll.scrollTo(0, (it.top - dp(48)).coerceAtLeast(0)) } }
    }

    private fun sectionHeader(@StringRes title: Int) = TextView(host).apply {
        setText(title)
        setTextAppearance(com.google.android.material.R.style.TextAppearance_Material3_LabelLarge)
        setTextColor(MaterialColors.getColor(host, androidx.appcompat.R.attr.colorPrimary, 0))
        setPadding(0, dp(12), 0, dp(4))
        androidx.core.view.ViewCompat.setAccessibilityHeading(this, true)
    }

    private fun optionRow(option: WearFaceSlotOption, selected: Boolean, onPick: () -> Unit): View {
        val onContainer = MaterialColors.getColor(host, com.google.android.material.R.attr.colorOnPrimaryContainer, 0)
        val onSurface = MaterialColors.getColor(host, com.google.android.material.R.attr.colorOnSurface, 0)
        val onSurfaceVariant = MaterialColors.getColor(host, com.google.android.material.R.attr.colorOnSurfaceVariant, 0)
        val primary = MaterialColors.getColor(host, androidx.appcompat.R.attr.colorPrimary, 0)
        val label = host.getString(option.labelRes())
        val behavior = host.getString(option.behaviorRes())
        return LinearLayout(host).apply {
            tag = option.name
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            minimumHeight = dp(48)
            setPadding(dp(8), dp(4), dp(8), dp(4))
            if (selected) {
                setBackgroundColor(MaterialColors.getColor(host, com.google.android.material.R.attr.colorPrimaryContainer, 0))
            } else {
                val ripple = TypedValue()
                host.theme.resolveAttribute(android.R.attr.selectableItemBackground, ripple, true)
                setBackgroundResource(ripple.resourceId)
            }
            isClickable = true
            isFocusable = true
            isSelected = selected
            contentDescription = "$label, $behavior"
            setOnClickListener { onPick() }
            addView(ImageView(host).apply {
                setImageResource(option.iconRes())
                imageTintList = ColorStateList.valueOf(if (selected) primary else onSurfaceVariant)
                importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_NO
            }, LinearLayout.LayoutParams(dp(24), dp(24)))
            addView(LinearLayout(host).apply {
                orientation = LinearLayout.VERTICAL
                setPadding(dp(12), 0, dp(12), 0)
                addView(TextView(host).apply {
                    text = label
                    setTextAppearance(com.google.android.material.R.style.TextAppearance_Material3_BodyMedium)
                    setTextColor(if (selected) onContainer else onSurface)
                    if (selected) setTypeface(typeface, Typeface.BOLD)
                })
                addView(TextView(host).apply {
                    text = behavior
                    setTextAppearance(com.google.android.material.R.style.TextAppearance_Material3_BodySmall)
                    setTextColor(if (selected) onContainer else onSurfaceVariant)
                })
            }, LinearLayout.LayoutParams(0, -2, 1f))
            if (selected) {
                addView(ImageView(host).apply {
                    setImageResource(R.drawable.ic_check)
                    imageTintList = ColorStateList.valueOf(primary)
                    importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_NO
                }, LinearLayout.LayoutParams(dp(24), dp(24)))
            }
        }
    }

    private fun dropdown(id: Int, @StringRes title: Int, entries: List<String>, onSelect: (Int) -> Unit) =
        SettingsDropdownRow(host).apply {
            this.id = id
            setTitle(title)
            setEntries(entries)
            setSelection(0)
            setOnItemSelectedListener(onSelect)
            setPadding(0, dp(8), 0, dp(8))
        }

    private fun text(value: String, id: Int) = TextView(host).apply {
        this.id = id
        text = value
        setTextAppearance(com.google.android.material.R.style.TextAppearance_Material3_BodyMedium)
        setPadding(0, dp(8), 0, dp(8))
    }

    private fun zoneRowId(slot: WearFaceSlot): Int = when (slot) {
        WearFaceSlot.OUTER_LEFT -> R.id.settings_watch_zone_outer_left
        WearFaceSlot.INNER_LEFT -> R.id.settings_watch_zone_inner_left
        WearFaceSlot.INNER_RIGHT -> R.id.settings_watch_zone_inner_right
        WearFaceSlot.OUTER_RIGHT -> R.id.settings_watch_zone_outer_right
        WearFaceSlot.TOP_LEFT -> R.id.settings_watch_zone_top_left
        WearFaceSlot.TOP_RIGHT -> R.id.settings_watch_zone_top_right
    }

    private fun dp(value: Int) = (value * host.resources.displayMetrics.density + .5f).toInt()
}

@StringRes
private fun WearFaceSlot.labelRes(): Int = when (this) {
    WearFaceSlot.OUTER_LEFT -> R.string.wear_face_slot_outer_left
    WearFaceSlot.INNER_LEFT -> R.string.wear_face_slot_inner_left
    WearFaceSlot.INNER_RIGHT -> R.string.wear_face_slot_inner_right
    WearFaceSlot.OUTER_RIGHT -> R.string.wear_face_slot_outer_right
    WearFaceSlot.TOP_LEFT -> R.string.wear_face_slot_top_left
    WearFaceSlot.TOP_RIGHT -> R.string.wear_face_slot_top_right
}

@StringRes
private fun WearFaceSlotOptionGroup.labelRes(): Int = when (this) {
    WearFaceSlotOptionGroup.WATCH_PROGRAMS -> R.string.wear_face_slot_section_watch_programs
    WearFaceSlotOptionGroup.HIKING_READINGS -> R.string.wear_face_slot_section_hiking_readings
    WearFaceSlotOptionGroup.SYSTEM -> R.string.wear_face_slot_section_system
    WearFaceSlotOptionGroup.NONE -> R.string.wear_face_slot_section_none
}

// An exhaustive when rather than a map: a constant added to the enum without an icon, a label and a behaviour
// fails the build here instead of showing a blank row.
@DrawableRes
private fun WearFaceSlotOption.iconRes(): Int = when (this) {
    WearFaceSlotOption.DEST_TOURIST -> R.drawable.ic_tourist
    WearFaceSlotOption.DEST_WATER_FLASHLIGHT -> R.drawable.ic_water_flashlight
    WearFaceSlotOption.DEST_SOS -> R.drawable.ic_sos
    WearFaceSlotOption.DEST_STOPWATCH -> R.drawable.ic_stopwatch
    WearFaceSlotOption.DEST_HOME -> R.drawable.ic_apps
    WearFaceSlotOption.HIKE_SUN -> R.drawable.ic_sunset
    WearFaceSlotOption.HIKE_PRESSURE -> R.drawable.ic_air_pressure
    WearFaceSlotOption.HIKE_ALTITUDE -> R.drawable.ic_altitude
    WearFaceSlotOption.HIKE_TRIP_DISTANCE -> R.drawable.ic_route_distance
    WearFaceSlotOption.SYS_BATTERY -> R.drawable.ic_battery
    WearFaceSlotOption.SYS_DATE -> R.drawable.ic_gesture_action_calendar
    WearFaceSlotOption.SYS_NEXT_ALARM,
    WearFaceSlotOption.SYS_ALARMS -> R.drawable.ic_gesture_action_alarm
    WearFaceSlotOption.SYS_TIMER -> R.drawable.ic_schedule
    WearFaceSlotOption.SYS_SCREEN_OFF -> R.drawable.ic_night_mode
    WearFaceSlotOption.NONE -> R.drawable.ic_gesture_action_none
}

@StringRes
private fun WearFaceSlotOption.labelRes(): Int = when (this) {
    WearFaceSlotOption.DEST_TOURIST -> R.string.wear_face_slot_opt_tourist
    WearFaceSlotOption.DEST_WATER_FLASHLIGHT -> R.string.wear_face_slot_opt_water_flashlight
    WearFaceSlotOption.DEST_SOS -> R.string.wear_face_slot_opt_sos
    WearFaceSlotOption.DEST_STOPWATCH -> R.string.wear_face_slot_opt_stopwatch
    WearFaceSlotOption.DEST_HOME -> R.string.wear_face_slot_opt_home
    WearFaceSlotOption.HIKE_SUN -> R.string.wear_face_slot_opt_hike_sun
    WearFaceSlotOption.HIKE_PRESSURE -> R.string.wear_face_slot_opt_hike_pressure
    WearFaceSlotOption.HIKE_ALTITUDE -> R.string.wear_face_slot_opt_hike_altitude
    WearFaceSlotOption.HIKE_TRIP_DISTANCE -> R.string.wear_face_slot_opt_hike_trip_distance
    WearFaceSlotOption.SYS_BATTERY -> R.string.wear_face_slot_opt_battery
    WearFaceSlotOption.SYS_DATE -> R.string.wear_face_slot_opt_date
    WearFaceSlotOption.SYS_NEXT_ALARM -> R.string.wear_face_slot_opt_next_alarm
    WearFaceSlotOption.SYS_ALARMS -> R.string.wear_face_slot_opt_alarms
    WearFaceSlotOption.SYS_TIMER -> R.string.wear_face_slot_opt_timer
    WearFaceSlotOption.SYS_SCREEN_OFF -> R.string.wear_face_slot_opt_screen_off
    WearFaceSlotOption.NONE -> R.string.wear_face_slot_opt_none
}

/** S4944: explains what this option draws in the watch-face zone and what tapping it does. */
@StringRes
private fun WearFaceSlotOption.behaviorRes(): Int = when (this) {
    WearFaceSlotOption.DEST_TOURIST,
    WearFaceSlotOption.DEST_WATER_FLASHLIGHT,
    WearFaceSlotOption.DEST_SOS,
    WearFaceSlotOption.DEST_STOPWATCH,
    WearFaceSlotOption.DEST_HOME -> R.string.wear_face_slot_behavior_shortcut
    WearFaceSlotOption.HIKE_SUN,
    WearFaceSlotOption.HIKE_PRESSURE,
    WearFaceSlotOption.HIKE_ALTITUDE,
    WearFaceSlotOption.HIKE_TRIP_DISTANCE -> R.string.wear_face_slot_behavior_hiking
    WearFaceSlotOption.SYS_BATTERY -> R.string.wear_face_slot_behavior_battery
    WearFaceSlotOption.SYS_DATE -> R.string.wear_face_slot_behavior_date
    WearFaceSlotOption.SYS_NEXT_ALARM -> R.string.wear_face_slot_behavior_next_alarm
    WearFaceSlotOption.SYS_ALARMS,
    WearFaceSlotOption.SYS_TIMER -> R.string.wear_face_slot_behavior_system_screen
    WearFaceSlotOption.SYS_SCREEN_OFF -> R.string.wear_face_slot_behavior_screen_off
    WearFaceSlotOption.NONE -> R.string.wear_face_slot_behavior_none
}

@StringRes
private fun WearClockPalette.labelRes(): Int = when (this) {
    WearClockPalette.DYNAMIC -> R.string.settings_watch_face_palette_dynamic
    WearClockPalette.GREEN -> R.string.settings_watch_face_palette_green
    WearClockPalette.PINK -> R.string.settings_watch_face_palette_pink
    WearClockPalette.BLUE -> R.string.settings_watch_face_palette_blue
}

@StringRes
private fun WearClockTypeface.labelRes(): Int = when (this) {
    WearClockTypeface.DEFAULT -> R.string.settings_watch_face_font_default
    WearClockTypeface.CONDENSED -> R.string.settings_watch_face_font_condensed
    WearClockTypeface.SERIF -> R.string.settings_watch_face_font_serif
    WearClockTypeface.MONOSPACE -> R.string.settings_watch_face_font_monospace
    WearClockTypeface.CASUAL -> R.string.settings_watch_face_font_casual
    WearClockTypeface.BEBAS -> R.string.wear_face_font_bebas
    WearClockTypeface.AUDIOWIDE -> R.string.wear_face_font_audiowide
    WearClockTypeface.LOBSTER -> R.string.wear_face_font_lobster
    WearClockTypeface.PACIFICO -> R.string.wear_face_font_pacifico
    WearClockTypeface.ABRIL -> R.string.wear_face_font_abril
    WearClockTypeface.RIGHTEOUS -> R.string.wear_face_font_righteous
    WearClockTypeface.PIXEL -> R.string.wear_face_font_pixel
    WearClockTypeface.SHARETECH -> R.string.wear_face_font_sharetech
    WearClockTypeface.STENCIL -> R.string.wear_face_font_stencil
    WearClockTypeface.MONOTON -> R.string.wear_face_font_monoton
    WearClockTypeface.BUNGEE -> R.string.wear_face_font_bungee
    WearClockTypeface.TERMINAL -> R.string.wear_face_font_terminal
    WearClockTypeface.BLACKLETTER -> R.string.wear_face_font_blackletter
    WearClockTypeface.BANGERS -> R.string.wear_face_font_bangers
    WearClockTypeface.RUBIKMONO -> R.string.wear_face_font_rubikmono
}

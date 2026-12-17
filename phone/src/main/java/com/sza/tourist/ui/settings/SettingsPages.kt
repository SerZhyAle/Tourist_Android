package com.sza.tourist.ui.settings

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.view.View
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import android.widget.Toast
import androidx.activity.result.contract.ActivityResultContracts
import androidx.appcompat.app.AppCompatDelegate
import androidx.core.os.LocaleListCompat
import androidx.lifecycle.lifecycleScope
import com.google.android.material.button.MaterialButton
import com.google.android.material.card.MaterialCardView
import com.google.android.material.dialog.MaterialAlertDialogBuilder
import com.sza.tourist.BuildConfig
import com.sza.tourist.R
import com.sza.tourist.core.theme.ColorThemePrefs
import com.sza.tourist.core.util.PowerPolicyDecision
import com.sza.tourist.core.util.PowerPolicyReason
import com.sza.tourist.core.util.UiLanguageCatalog
import com.sza.tourist.domain.model.AppSettings
import com.sza.tourist.domain.model.PowerSavingTrigger
import com.sza.tourist.domain.model.UnitSystem
import com.sza.tourist.help.HelpLauncher
import com.sza.tourist.help.HelpTarget
import com.sza.tourist.ui.common.widget.CollapsibleSectionHeader
import com.sza.tourist.ui.common.widget.SettingsToggleRow
import com.sza.tourist.ui.common.widget.SettingsDropdownRow
import com.sza.tourist.ui.common.widget.SettingsSelectionRow
import com.sza.tourist.ui.settings.fragments.PermissionsManagementFragment
import com.sza.tourist.ui.settings.helpers.HomeWidgetSettingsHelper
import com.sza.tourist.ui.stopwatch.StopwatchSettingsDialogFragment
import com.sza.tourist.ui.tourist.customization.TouristTileCustomizationActivity
import com.sza.tourist.util.showBoundToHost
import com.sza.tourist.widget.registry.HomeWidgetCatalog
import com.sza.tourist.widget.registry.HomeWidgetPinner
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.io.IOException
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/** The General and Operations pages of the settings surface, built before the tabs switch between them. */
internal class SettingsPages(
    private val host: SettingsActivity,
    private val model: SettingsViewModel,
    private val homeWidgetCatalog: HomeWidgetCatalog,
    private val homeWidgetPinner: HomeWidgetPinner,
    private val batteryLevelUnavailable: StateFlow<Boolean>,
    private val powerDecision: StateFlow<PowerPolicyDecision>,
    private val onLocaleChanged: () -> Unit,
    private val onGetWatchFace: () -> Unit,
    // TOURST-0133: the six watch face buttons and the clock style, drawn as a card of their own.
    private val watchFace: WatchFaceSettingsSection,
) {
    private lateinit var theme: SettingsDropdownRow
    private lateinit var units: SettingsDropdownRow
    private lateinit var awake: SettingsToggleRow
    private lateinit var disableAnimations: SettingsToggleRow
    private lateinit var powerSaving: SettingsDropdownRow
    private val sectionPrefs by lazy { host.getSharedPreferences("settings_sections", android.content.Context.MODE_PRIVATE) }
    private var exporting = false
    private var exportButton: MaterialButton? = null
    private val export = host.registerForActivityResult(ActivityResultContracts.CreateDocument("application/zip")) { uri ->
        if (uri == null) { setExporting(false); return@registerForActivityResult }
        host.lifecycleScope.launch {
            val success = withContext(Dispatchers.IO) {
                try {
                    val stream = host.contentResolver.openOutputStream(uri) ?: throw IOException("No output stream")
                    DiagnosticBundle.write(stream, BuildConfig.VERSION_NAME, Build.VERSION.SDK_INT,
                        Runtime.getRuntime().maxMemory() / (1024 * 1024))
                    true
                } catch (failure: IOException) {
                    timber.log.Timber.w(failure, "Diagnostic export failed")
                    false
                } catch (failure: SecurityException) {
                    timber.log.Timber.w(failure, "Diagnostic export permission denied")
                    false
                }
            }
            setExporting(false)
            Toast.makeText(host, if (success) R.string.settings_export_saved else R.string.settings_export_failed, Toast.LENGTH_LONG).show()
        }
    }

    /**
     * FastMediaSorter's General page for the kit's options (`fragment_settings_general.xml`): the Interface card with
     * its rows in the sorter's order, and the About card last (S4414, S4948; `ABOUT-PAGE` 1.1 items of TOURST-0115).
     */
    fun generalPage(settings: AppSettings): ScrollView = page(R.id.settings_main_page) { body ->
        body.addView(card("general.interface", R.string.settings_category_interface, R.drawable.ic_settings, R.id.settings_group_interface) { group ->
            UiLanguageCatalog.ensureInitialized(host)
            val supportedTags = UiLanguageCatalog.supportedTags
            val tags = listOf("") + supportedTags
            val labels = listOf(host.getString(R.string.settings_system)) +
                supportedTags.map { UiLanguageCatalog.displayName(it) }
            val currentTag = AppCompatDelegate.getApplicationLocales().toLanguageTags()
                .split(',')
                .firstOrNull { it.isNotBlank() }
            val selectedTag = currentTag?.let { UiLanguageCatalog.resolveTag(it) }.orEmpty()
            group.addView(dropdown(R.id.settings_language, R.string.settings_language,
                labels,
                tags.indexOf(selectedTag).coerceAtLeast(0)) { position ->
                val chosen = tags[position]
                val activeTag = AppCompatDelegate.getApplicationLocales().toLanguageTags()
                    .split(',')
                    .firstOrNull { it.isNotBlank() }
                    ?.let { UiLanguageCatalog.resolveTag(it) }
                    .orEmpty()
                if (chosen == activeTag) return@dropdown
                AppCompatDelegate.setApplicationLocales(LocaleListCompat.forLanguageTags(chosen))
                onLocaleChanged()
            })
            theme = dropdown(
                R.id.settings_theme,
                R.string.color_theme,
                host.resources.getStringArray(R.array.color_theme_options).toList(),
                ColorThemeRestartHelper.valueToPosition(settings.colorTheme),
            ) { position ->
                val newValue = ColorThemeRestartHelper.positionToValue(position)
                val currentValue = model.settings.value?.colorTheme ?: ColorThemePrefs.getMode(host)
                if (newValue == currentValue) return@dropdown
                showColorThemeRestartDialog(currentValue, newValue)
            }
            group.addView(theme)
            disableAnimations = SettingsToggleRow(host).apply {
                id = R.id.settings_disable_animations
                setTitle(R.string.pref_disable_animations_title)
                setSubtitle(R.string.pref_disable_animations_desc)
                setCheckedSilently(settings.disableAnimations)
                setOnCheckedChangeListener(model::setDisableAnimations)
            }
            group.addView(disableAnimations)
            powerSaving = dropdown(
                R.id.settings_power_saving,
                R.string.pref_power_saving_title,
                host.resources.getStringArray(R.array.power_saving_trigger_options).toList(),
                settings.powerSavingTrigger.ordinal,
            ) { position ->
                val trigger = PowerSavingTrigger.entries.getOrNull(position) ?: return@dropdown
                model.setPowerSavingTrigger(trigger)
            }
            bindPowerSavingRow(settings.powerSavingTrigger)
            group.addView(powerSaving)
            units = dropdown(R.id.settings_units, R.string.settings_units,
                listOf(host.getString(R.string.settings_metric), host.getString(R.string.settings_imperial)),
                UnitSystem.entries.indexOf(settings.unitSystem)) { model.setUnitSystem(UnitSystem.entries[it]) }
            group.addView(units)
        })
        body.addView(card("general.watch_face", R.string.settings_watch_face_title, R.drawable.ic_watch, R.id.settings_group_watch_face) { group ->
            watchFace.build(group)
        })
        body.addView(card("general.about",R.string.settings_category_about_app, R.drawable.ic_info, R.id.settings_group_about) { about ->
            aboutCard(about)
        })
    }

    /**
     * FastMediaSorter's Operations page (`fragment_settings_destinations.xml`, tab `settings_tab_operations`) for the
     * kit: the Additional programs card with the stopwatch options row (S1411 ADR-5, `rowOpenStopwatchSettings`) and
     * the System apps card with prevent sleep at its top (S0435).
     */
    fun operationsPage(settings: AppSettings): ScrollView = page(R.id.settings_operations_page) { body ->
        body.addView(card("operations.programs", R.string.settings_category_additional_programs, R.drawable.ic_tourist, R.id.settings_group_programs) { programs ->
            programs.addView(SettingsSelectionRow(host).apply {
                id = R.id.settings_customize_tourist_tiles
                setIcon(R.drawable.ic_tune)
                setTitle(R.string.tourist_customize_tiles_title)
                setSubtitle(R.string.tourist_customize_tiles_desc)
                setChevronVisible(true)
                setOnRowClickListener {
                    host.startActivity(TouristTileCustomizationActivity.createIntent(host))
                }
            })
            programs.addView(SettingsSelectionRow(host).apply {
                id = R.id.settings_open_stopwatch_settings
                setIcon(R.drawable.ic_settings)
                setTitle(R.string.stopwatch_settings_title)
                setSubtitle(R.string.setting_stopwatch_settings_desc)
                setChevronVisible(true)
                setOnRowClickListener {
                    if (host.supportFragmentManager.findFragmentByTag(StopwatchSettingsDialogFragment.TAG) == null) {
                        StopwatchSettingsDialogFragment.newInstance()
                            .show(host.supportFragmentManager, StopwatchSettingsDialogFragment.TAG)
                    }
                }
            })
            val addWidgetButton = command(
                R.string.settings_add_home_widget_title,
                R.drawable.ic_add,
                R.id.settings_add_home_widget,
            ) {}
            HomeWidgetSettingsHelper(
                button = addWidgetButton,
                activity = host,
                catalog = homeWidgetCatalog,
                pinner = homeWidgetPinner,
            ).setup()
            programs.addView(addWidgetButton)
        })
        body.addView(card("operations.system", R.string.setting_group_system_apps_title, R.drawable.ic_lock, R.id.settings_group_system) { system ->
            awake = SettingsToggleRow(host).apply {
                id = R.id.settings_awake
                setTitle(R.string.settings_awake)
                setSubtitle(R.string.settings_awake_description)
                setHelp(R.string.tooltip_prevent_sleep_title, R.string.tooltip_prevent_sleep_message)
                setCheckedSilently(settings.preventSleep)
                setOnCheckedChangeListener(model::setPreventSleep)
            }
            system.addView(awake)
        })
    }

    private fun aboutCard(body: LinearLayout) {
        val languageTag = TouristAboutLinks.currentLanguageTag(host)
        val installedFromPlay = TouristAboutLinks.isInstalledFromGooglePlay(host)
        body.addView(command(R.string.settings_category_permissions, R.drawable.ic_lock, R.id.settings_permissions) {
            host.supportFragmentManager
                .beginTransaction()
                .replace(android.R.id.content, PermissionsManagementFragment())
                .addToBackStack(null)
                .commit()
        })
        body.addView(text(host.getString(R.string.settings_description), R.id.settings_description))
        body.addView(text(host.getString(R.string.settings_version, BuildConfig.VERSION_NAME, BuildConfig.VERSION_CODE), R.id.settings_version))
        body.addView(text(host.getString(R.string.settings_author, TouristAboutLinks.AUTHOR_NAME) + " - " + TouristAboutLinks.AUTHOR_SITE_URL, R.id.settings_author))
        body.addView(command(R.string.settings_author_site, R.drawable.ic_info, R.id.settings_author_site) {
            openUrl(TouristAboutLinks.AUTHOR_SITE_URL)
        })
        body.addView(command(R.string.settings_official_site, R.drawable.ic_share, R.id.settings_product_site) {
            openUrl(TouristAboutLinks.productSiteUrl(languageTag))
        })
        body.addView(section("about.license", R.string.settings_license_title, R.id.settings_license, false) { legal ->
            legal.addView(text(host.getString(R.string.settings_license_text) + "\n\n" + BuildConfig.LICENSE_TEXT, View.NO_ID))
        })
        body.addView(section("about.privacy", R.string.settings_privacy_title, R.id.settings_privacy, false) { privacy ->
            privacy.addView(text(host.getString(R.string.settings_privacy_text), View.NO_ID))
        })
        body.addView(section("about.resources", R.string.settings_resources, R.id.settings_resources) { resources ->
            resources.addView(command(R.string.settings_help, R.drawable.ic_help_outline, R.id.settings_help) {
                HelpLauncher.open(host, HelpTarget("dashboard", "dashboard", null))
            })
            resources.addView(command(R.string.settings_online_guide, R.drawable.ic_share, R.id.settings_online_guide) {
                openUrl(TouristAboutLinks.guideUrl(languageTag))
            })
            resources.addView(text(host.getString(R.string.settings_diagnostics_description), R.id.settings_diagnostics_description))
            resources.addView(command(R.string.settings_export, R.drawable.ic_save, R.id.settings_export) {
                if (exporting) return@command
                setExporting(true)
                try {
                    export.launch("Tourist-logs-${SimpleDateFormat("yyyyMMdd-HHmmss", Locale.ROOT).format(Date())}.zip")
                } catch (failure: android.content.ActivityNotFoundException) {
                    setExporting(false)
                    Toast.makeText(host, R.string.settings_export_failed, Toast.LENGTH_LONG).show()
                }
            }.also { exportButton = it })
            resources.addView(text(host.getString(R.string.settings_resource_index), R.id.settings_resource_index))
        })
        body.addView(section("about.watch", R.string.settings_watch, R.id.settings_watch) { watch ->
            watch.addView(text(host.getString(R.string.settings_watch_app_mention), R.id.settings_watch_app_mention))
            watch.addView(command(R.string.settings_watch_app_page, R.drawable.ic_share, R.id.settings_watch_app_link) {
                openUrl(TouristAboutLinks.watchAppAboutUrl(installedFromPlay, languageTag))
            })
            watch.addView(text(host.getString(R.string.settings_watch_description), R.id.settings_watch_description))
            watch.addView(command(R.string.settings_watch_face_page, R.drawable.ic_share, R.id.settings_watch_face_link) {
                openUrl(TouristAboutLinks.watchFaceAboutUrl(installedFromPlay, languageTag))
            })
            watch.addView(command(R.string.wear_watchface_button, R.drawable.ic_share, R.id.settings_watch_face) {
                onGetWatchFace()
            })
        })
        body.addView(section("about.related", R.string.settings_related, R.id.settings_related) { related ->
            related.addView(text(host.getString(R.string.settings_related_description), R.id.settings_related_description))
        })
    }

    fun bind(settings: AppSettings) {
        if (!::units.isInitialized) return
        theme.setSelection(ColorThemeRestartHelper.valueToPosition(settings.colorTheme))
        units.setSelection(UnitSystem.entries.indexOf(settings.unitSystem))
        awake.setCheckedSilently(settings.preventSleep)
        disableAnimations.setCheckedSilently(settings.disableAnimations)
        bindPowerSavingRow(settings.powerSavingTrigger)
    }

    fun bindPowerSavingState(settings: AppSettings) {
        if (!::powerSaving.isInitialized) return
        bindPowerSavingRow(settings.powerSavingTrigger)
    }

    private fun bindPowerSavingRow(trigger: PowerSavingTrigger) {
        val position = trigger.ordinal
        if (powerSaving.getSelectedIndex() != position) powerSaving.setSelection(position)

        val threshold = trigger.thresholdPercent
        val state = when {
            // S2707: ahead of the SAVING guard so a device reporting no battery charge always shows why
            // the threshold options do nothing.
            threshold != null && batteryLevelUnavailable.value ->
                host.getString(R.string.pref_power_saving_state_no_battery)
            else -> when (powerDecision.value.reason) {
                PowerPolicyReason.USER_ALWAYS -> host.getString(R.string.pref_power_saving_state_always)
                PowerPolicyReason.LOW_BATTERY ->
                    threshold?.let { host.getString(R.string.pref_power_saving_state_low_battery, it) }
                PowerPolicyReason.SYSTEM_SAVER -> host.getString(R.string.pref_power_saving_state_system_saver)
                PowerPolicyReason.NONE, PowerPolicyReason.ANIMATION_SWITCH -> null
            }
        }
        val base = host.getString(R.string.pref_power_saving_desc)
        powerSaving.setSubtitle(if (state == null) base else "$base\n$state")
    }

    private fun showColorThemeRestartDialog(previousValue: String, newValue: String) {
        MaterialAlertDialogBuilder(host)
            .setTitle(R.string.restart_app_title)
            .setMessage(R.string.restart_app_color_theme_message)
            .setCancelable(false)
            .setPositiveButton(R.string.restart) { _, _ ->
                host.lifecycleScope.launch {
                    model.setColorThemeAwaitingWrite(newValue)
                    ColorThemePrefs.applyMode(newValue)
                    ColorThemeRestartHelper.markReturnToSettings(host)
                    ColorThemeRestartHelper.restartApp(host)
                }
            }
            .setNegativeButton(R.string.cancel) { dialog, _ ->
                theme.setSelection(ColorThemeRestartHelper.valueToPosition(previousValue))
                dialog.dismiss()
            }
            .showBoundToHost(host)
    }

    private fun page(id: Int, build: (LinearLayout) -> Unit): ScrollView = ScrollView(host).apply {
        this.id = id
        isFillViewport = true
        addView(column().apply {
            setPadding(0, dimen(R.dimen.margin_small), 0, dimen(R.dimen.margin_small))
            build(this)
        })
    }

    private fun column() = LinearLayout(host).apply { orientation = LinearLayout.VERTICAL }

    private fun text(value: String, id: Int) = TextView(host).apply {
        this.id = id
        text = value
        setTextAppearance(com.google.android.material.R.style.TextAppearance_Material3_BodyMedium)
        setPadding(0, dp(8), 0, dp(8))
    }

    private fun dropdown(id: Int, title: Int, entries: List<String>, selection: Int, onSelect: (Int) -> Unit) =
        SettingsDropdownRow(host).apply {
            this.id = id
            setTitle(title)
            setEntries(entries)
            setSelection(selection)
            setOnItemSelectedListener(onSelect)
            setPadding(0, dp(8), 0, dp(8))
        }

    private fun command(title: Int, glyph: Int, id: Int, action: () -> Unit) =
        MaterialButton(android.view.ContextThemeWrapper(host, R.style.Widget_Tourist_Button_Command), null,
            com.google.android.material.R.attr.materialButtonOutlinedStyle).apply {
            this.id = id
            setText(title)
            setIconResource(glyph)
            cornerRadius = dp(4)
            minHeight = dp(48)
            maxLines = Int.MAX_VALUE
            ellipsize = null
            layoutParams = LinearLayout.LayoutParams(-2, -2)
            setOnClickListener { action() }
        }

    /**
     * One settings group card of FastMediaSorter's pages: a [MaterialCardView] holding a [CollapsibleSectionHeader]
     * with its category glyph and the group's container below it.
     */
    private fun card(key: String, title: Int, icon: Int, id: Int, build: (LinearLayout) -> Unit) = MaterialCardView(host).apply {
        this.id = id
        radius = dimen(R.dimen.card_corner_radius).toFloat()
        cardElevation = dimen(R.dimen.card_elevation).toFloat()
        setContentPadding(0, 0, 0, 0)
        addView(section(key, title, View.NO_ID, true, icon, build))
        layoutParams = LinearLayout.LayoutParams(-1, -2).apply {
            marginStart = dimen(R.dimen.margin_small)
            marginEnd = dimen(R.dimen.margin_small)
            bottomMargin = dimen(R.dimen.margin_medium)
        }
    }

    /** A [CollapsibleSectionHeader] and its container; the expanded state is remembered per [key]. */
    private fun section(
        key: String,
        title: Int,
        id: Int,
        initiallyExpanded: Boolean = true,
        icon: Int = 0,
        build: (LinearLayout) -> Unit,
    ) = column().apply {
        this.id = id
        val container = column().apply {
            val pad = dimen(R.dimen.margin_small)
            setPadding(pad, pad, pad, pad)
            build(this)
        }
        val expanded = sectionPrefs.getBoolean(key, initiallyExpanded)
        val header = CollapsibleSectionHeader(host).apply {
            setTitle(title)
            if (icon != 0) setIcon(icon)
            setExpanded(expanded, notify = false)
            setOnExpandedChangeListener { open ->
                container.visibility = if (open) View.VISIBLE else View.GONE
                sectionPrefs.edit().putBoolean(key, open).apply()
            }
        }
        container.visibility = if (header.isExpanded()) View.VISIBLE else View.GONE
        addView(header, LinearLayout.LayoutParams(-1, -2))
        addView(container, LinearLayout.LayoutParams(-1, -2))
        if (id != View.NO_ID) layoutParams = LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(8) }
    }

    private fun openUrl(url: String) {
        try {
            host.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(url)))
        } catch (failure: android.content.ActivityNotFoundException) {
            timber.log.Timber.w(failure, "No browser for %s", url)
            Toast.makeText(host, R.string.wear_install_no_browser, Toast.LENGTH_SHORT).show()
        }
    }

    private fun setExporting(value: Boolean) { exporting = value; exportButton?.isEnabled = !value }
    private fun dimen(id: Int) = host.resources.getDimensionPixelSize(id)
    private fun dp(value: Int) = (value * host.resources.displayMetrics.density + .5f).toInt()
}

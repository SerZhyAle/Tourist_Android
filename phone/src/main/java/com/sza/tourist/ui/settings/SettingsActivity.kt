package com.sza.tourist.ui.settings

import android.content.res.ColorStateList
import android.os.Bundle
import android.util.TypedValue
import android.view.Gravity
import android.view.View
import android.view.ViewGroup
import android.widget.FrameLayout
import android.widget.ImageButton
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import androidx.activity.OnBackPressedCallback
import androidx.activity.viewModels
import androidx.appcompat.app.AppCompatActivity
import androidx.core.view.ViewCompat
import androidx.core.view.WindowInsetsCompat
import androidx.core.view.doOnLayout
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.lifecycleScope
import androidx.lifecycle.repeatOnLifecycle
import com.google.android.material.color.MaterialColors
import com.google.android.material.tabs.TabLayout
import com.sza.tourist.R
import com.sza.tourist.core.AppShortcutsManager
import com.sza.tourist.core.power.PowerStateObserver
import com.sza.tourist.core.theme.ColorThemePrefs
import com.sza.tourist.help.HelpButton
import com.sza.tourist.ui.wear.helpers.WatchFaceInstallActionManager
import com.sza.tourist.widget.registry.HomeWidgetCatalog
import com.sza.tourist.widget.registry.HomeWidgetPinner
import dagger.hilt.android.AndroidEntryPoint
import kotlinx.coroutines.launch
import javax.inject.Inject

/**
 * The settings surface in FastMediaSorter's anatomy (TOURST-0127): a title row on the primary colour (back, the
 * settings glyph and title, help) above a tab row of pages - General and Management (`settings_tab_operations`) -
 * each page a column of cards with a collapsible header.
 */
@AndroidEntryPoint
class SettingsActivity : AppCompatActivity() {
    @Inject
    lateinit var homeWidgetCatalog: HomeWidgetCatalog

    @Inject
    lateinit var homeWidgetPinner: HomeWidgetPinner

    @Inject
    lateinit var appShortcutsManager: AppShortcutsManager

    @Inject
    lateinit var powerStateObserver: PowerStateObserver

    private val model: SettingsViewModel by viewModels()
    private val watchFaceModel: WearFaceSettingsViewModel by viewModels()
    private val pages = linkedMapOf<String, ScrollView>()
    private lateinit var content: FrameLayout
    private lateinit var tabs: TabLayout
    private var selected = PAGE_GENERAL
    private val navigationPrefs by lazy { getSharedPreferences("settings_navigation", MODE_PRIVATE) }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        ColorThemePrefs.applyThemeOverlay(this)
        selected = savedInstanceState?.getString("page") ?: navigationPrefs.getString("page", PAGE_GENERAL) ?: PAGE_GENERAL
        if (selected !in PAGE_KEYS) selected = PAGE_GENERAL
        val shell = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
        shell.addView(toolbarContainer())
        content = FrameLayout(this).apply { id = R.id.settings_content }
        shell.addView(content, LinearLayout.LayoutParams(-1, 0, 1f))
        setContentView(shell)
        tabs.getTabAt(PAGE_KEYS.indexOf(selected))?.select()
        ViewCompat.setOnApplyWindowInsetsListener(shell) { v, insets ->
            val bars = insets.getInsets(WindowInsetsCompat.Type.systemBars() or WindowInsetsCompat.Type.displayCutout())
            v.setPadding(bars.left, bars.top, bars.right, bars.bottom)
            insets
        }
        content.addView(TextView(this).apply { setText(R.string.settings_loading); setPadding(dp(16), dp(16), dp(16), dp(16)) })
        // S0066: the "Get the watch face" action of the About card; created here so it collects from the first frame on.
        val watchFaceInstall = WatchFaceInstallActionManager(this)
        val pageFactory = SettingsPages(
            host = this,
            model = model,
            homeWidgetCatalog = homeWidgetCatalog,
            homeWidgetPinner = homeWidgetPinner,
            batteryLevelUnavailable = powerStateObserver.batteryLevelUnavailable,
            powerDecision = powerStateObserver.decision,
            onLocaleChanged = { appShortcutsManager.requestRefresh() },
            onGetWatchFace = { watchFaceInstall.install() },
            watchFace = WatchFaceSettingsSection(this, watchFaceModel),
        )
        lifecycleScope.launch {
            repeatOnLifecycle(Lifecycle.State.STARTED) {
                launch {
                    model.settings.collect { settings ->
                        if (settings == null) return@collect
                        if (pages.isEmpty()) {
                            pages[PAGE_GENERAL] = pageFactory.generalPage(settings)
                            pages[PAGE_OPERATIONS] = pageFactory.operationsPage(settings)
                            content.removeAllViews()
                            pages.forEach { (key, page) ->
                                page.visibility = if (key == selected) View.VISIBLE else View.GONE
                                content.addView(page, FrameLayout.LayoutParams(-1, -1))
                                restoreViewport(key, page)
                            }
                            showPage(selected)
                        }
                        pageFactory.bind(settings)
                    }
                }
                launch {
                    powerStateObserver.batteryLevelUnavailable.collect {
                        model.settings.value?.let { pageFactory.bindPowerSavingState(it) }
                    }
                }
                launch {
                    powerStateObserver.decision.collect {
                        model.settings.value?.let { pageFactory.bindPowerSavingState(it) }
                    }
                }
            }
        }
        onBackPressedDispatcher.addCallback(this, object : OnBackPressedCallback(true) {
            override fun handleOnBackPressed() {
                if (supportFragmentManager.backStackEntryCount > 0) supportFragmentManager.popBackStack() else finish()
            }
        })
    }

    /** FastMediaSorter `activity_settings.xml` toolbarContainer: the title row, then the tab row. */
    private fun toolbarContainer(): LinearLayout {
        val primary = MaterialColors.getColor(this, androidx.appcompat.R.attr.colorPrimary, 0)
        val onPrimary = MaterialColors.getColor(this, com.google.android.material.R.attr.colorOnPrimary, 0)
        val onPrimaryTint = ColorStateList.valueOf(onPrimary)
        val container = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setBackgroundColor(primary)
        }
        val titleRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
        }
        titleRow.addView(ImageButton(this).apply {
            id = R.id.settings_back
            setImageResource(R.drawable.ic_arrow_back)
            imageTintList = onPrimaryTint
            setBackgroundResource(borderlessBackground())
            contentDescription = getString(R.string.settings_back)
            setOnClickListener { finish() }
        }, LinearLayout.LayoutParams(dimen(R.dimen.touch_target_min_height), -1))
        titleRow.addView(TextView(this).apply {
            id = R.id.settings_title
            setText(R.string.settings_title)
            setCompoundDrawablesRelativeWithIntrinsicBounds(R.drawable.ic_settings, 0, 0, 0)
            compoundDrawableTintList = onPrimaryTint
            compoundDrawablePadding = dimen(R.dimen.toolbar_title_icon_gap)
            setTextAppearance(com.google.android.material.R.style.TextAppearance_Material3_TitleLarge)
            setTextColor(onPrimary)
            setTypeface(typeface, android.graphics.Typeface.BOLD)
            ViewCompat.setAccessibilityHeading(this, true)
        }, LinearLayout.LayoutParams(-2, -2))
        titleRow.addView(View(this), LinearLayout.LayoutParams(0, 0, 1f))
        titleRow.addView(HelpButton(this).apply {
            id = R.id.helpButton
            imageTintList = onPrimaryTint
        }, LinearLayout.LayoutParams(dimen(R.dimen.touch_target_min_height), dimen(R.dimen.touch_target_min_height)))
        container.addView(titleRow, LinearLayout.LayoutParams(-1, dimen(R.dimen.touch_target_min_height)))
        tabs = TabLayout(this).apply {
            setBackgroundColor(android.graphics.Color.TRANSPARENT)
            tabMode = TabLayout.MODE_FIXED
            tabGravity = TabLayout.GRAVITY_FILL
            setTabTextColors(androidx.core.graphics.ColorUtils.setAlphaComponent(onPrimary, 0xB3), onPrimary)
            setSelectedTabIndicatorColor(onPrimary)
            PAGE_KEYS.forEach { key -> addTab(newTab().setText(pageTitle(key)).setTag(key), false) }
            addOnTabSelectedListener(object : TabLayout.OnTabSelectedListener {
                override fun onTabSelected(tab: TabLayout.Tab) { (tab.tag as? String)?.let(::showPage) }
                override fun onTabUnselected(tab: TabLayout.Tab) = Unit
                override fun onTabReselected(tab: TabLayout.Tab) = Unit
            })
        }
        for (index in 0 until tabs.tabCount) {
            tabs.getTabAt(index)?.view?.id = if (PAGE_KEYS[index] == PAGE_GENERAL) R.id.settings_nav_main else R.id.settings_nav_operations
        }
        container.addView(tabs, LinearLayout.LayoutParams(-1, ViewGroup.LayoutParams.WRAP_CONTENT))
        return container
    }

    private fun showPage(key: String) {
        selected = key
        val index = PAGE_KEYS.indexOf(key)
        if (::tabs.isInitialized && tabs.selectedTabPosition != index) tabs.getTabAt(index)?.select()
        if (pages.isEmpty()) return
        pages.forEach { (id, page) -> page.visibility = if (id == key) View.VISIBLE else View.GONE }
        navigationPrefs.edit().putString("page", key).apply()
        ViewCompat.setAccessibilityPaneTitle(content, getString(pageTitle(key)))
    }

    private fun pageTitle(key: String) = if (key == PAGE_GENERAL) R.string.settings_tab_general else R.string.settings_tab_operations

    private fun restoreViewport(key: String, page: ScrollView) {
        page.doOnLayout {
            val body = page.getChildAt(0) as ViewGroup
            val anchorId = navigationPrefs.getInt("$key.anchor", View.NO_ID)
            val anchor = body.findViewById<View>(anchorId)
            if (anchor != null) page.scrollTo(0, anchor.top - navigationPrefs.getInt("$key.offset", 0))
        }
    }

    override fun onStop() {
        val edit = navigationPrefs.edit()
        pages.forEach { (key, page) ->
            val body = page.getChildAt(0) as ViewGroup
            val anchor = (0 until body.childCount).map { body.getChildAt(it) }
                .firstOrNull { it.bottom > page.scrollY && it.id != View.NO_ID }
            if (anchor != null) edit.putInt("$key.anchor", anchor.id).putInt("$key.offset", anchor.top - page.scrollY)
        }
        edit.apply()
        super.onStop()
    }

    override fun onSaveInstanceState(outState: Bundle) {
        outState.putString("page", selected)
        super.onSaveInstanceState(outState)
    }

    private fun borderlessBackground(): Int {
        val value = TypedValue()
        theme.resolveAttribute(android.R.attr.selectableItemBackgroundBorderless, value, true)
        return value.resourceId
    }

    private fun dimen(id: Int) = resources.getDimensionPixelSize(id)
    private fun dp(value: Int) = (value * resources.displayMetrics.density + .5f).toInt()

    private companion object {
        const val PAGE_GENERAL = "general"
        const val PAGE_OPERATIONS = "operations"
        val PAGE_KEYS = listOf(PAGE_GENERAL, PAGE_OPERATIONS)
    }
}

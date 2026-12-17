package com.sza.tourist.ui.tourist

import android.content.Intent
import android.os.Bundle
import androidx.activity.result.contract.ActivityResultContracts
import androidx.activity.viewModels
import androidx.core.view.MenuItemCompat
import androidx.core.view.isVisible
import androidx.recyclerview.widget.GridLayoutManager
import androidx.recyclerview.widget.SimpleItemAnimator
import com.sza.tourist.R
import com.sza.tourist.core.format.QuantityFormatter
import com.sza.tourist.core.ui.BaseActivity
import com.sza.tourist.databinding.ActivityTouristInfoBinding
import com.sza.tourist.domain.model.tourist.SavedSpot
import com.sza.tourist.domain.model.tourist.TouristTileType
import com.sza.tourist.domain.unit.UnitSystemProvider
import com.sza.tourist.help.HelpLauncher
import com.sza.tourist.help.HelpUi
import com.sza.tourist.ui.flashlight.LightsActivity
import com.sza.tourist.ui.main.helpers.MainWatchInstallOfferDependencies
import com.sza.tourist.ui.main.helpers.MainWatchInstallOfferManager
import com.sza.tourist.ui.settings.ColorThemeRestartHelper
import com.sza.tourist.ui.settings.SettingsActivity
import com.sza.tourist.ui.stopwatch.StopwatchActivity
import com.sza.tourist.ui.tourist.counter.TouristCounterActivity
import com.sza.tourist.ui.tourist.helpers.TouristActionsManager
import com.sza.tourist.ui.tourist.helpers.TouristHeroTileManager
import com.sza.tourist.ui.tourist.helpers.TouristPermissionManager
import com.sza.tourist.ui.tourist.helpers.TouristSavedSpotsSheetManager
import com.sza.tourist.ui.tourist.helpers.TouristSecondaryTilesAdapter
import com.sza.tourist.ui.tourist.helpers.TouristSpotDialogsManager
import com.sza.tourist.ui.tourist.helpers.TouristSpotFeedbackManager
import com.sza.tourist.ui.tourist.helpers.TouristTileContentManager
import com.sza.tourist.ui.tourist.helpers.TouristTileValueFormatter
import com.sza.tourist.ui.tourist.helpers.TouristTripResetDialogManager
import com.sza.tourist.utils.applySystemBarInsetPadding
import com.sza.tourist.utils.collectOnLifecycle
import dagger.hilt.android.AndroidEntryPoint
import timber.log.Timber
import javax.inject.Inject

/**
 * Tourist dashboard displaying live telemetry and navigational tiles.
 */
@AndroidEntryPoint
class TouristInfoActivity : BaseActivity<ActivityTouristInfoBinding>() {

    private val viewModel: TouristInfoViewModel by viewModels()

    @Inject
    lateinit var quantityFormatter: QuantityFormatter

    @Inject
    lateinit var unitSystemProvider: UnitSystemProvider

    // One-time offer of the watch app and watch face on launcher entry.
    @Inject
    lateinit var watchInstallOffer: MainWatchInstallOfferDependencies

    private lateinit var heroTileManager: TouristHeroTileManager
    private lateinit var secondaryTilesAdapter: TouristSecondaryTilesAdapter
    private lateinit var actionsManager: TouristActionsManager
    private lateinit var permissionManager: TouristPermissionManager
    private lateinit var savedSpotsSheetManager: TouristSavedSpotsSheetManager
    private lateinit var spotDialogsManager: TouristSpotDialogsManager
    private lateinit var spotFeedbackManager: TouristSpotFeedbackManager
    private lateinit var tripResetDialogManager: TouristTripResetDialogManager

    private val tripResetCallbacks = object : TouristTripResetDialogManager.Callbacks {
        override fun onSaveAndReset(title: String) = viewModel.saveAndResetTrip(title)
        override fun onResetWithoutSaving() = viewModel.resetTripWithoutSaving()
    }

    private val permissionLauncher =
        registerForActivityResult(ActivityResultContracts.RequestMultiplePermissions()) {
            runWhenViewsReady { onResumeWithViews() }
        }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (isTaskRoot) {
            binding.toolbar.navigationIcon = null
            binding.toolbar.navigationContentDescription = null
        }
        val returningToSettings = savedInstanceState == null && ColorThemeRestartHelper.consumeReturnToSettings(this)
        if (returningToSettings) {
            startActivity(Intent(this, SettingsActivity::class.java))
        } else if (savedInstanceState == null && isLauncherEntry(intent)) {
            MainWatchInstallOfferManager(
                activity = this,
                findOffer = watchInstallOffer.findOffer,
                openWatchApp = watchInstallOffer.openWatchApp,
                openWatchFace = watchInstallOffer.openWatchFace,
                ioDispatcher = watchInstallOffer.ioDispatcher,
            ).offerIfNeeded()
        }
    }

    override fun getViewBinding(): ActivityTouristInfoBinding =
        ActivityTouristInfoBinding.inflate(layoutInflater)

    override fun setupViews() {
        binding.touristRoot.applySystemBarInsetPadding()
        if (isTaskRoot) {
            binding.toolbar.setNavigationOnClickListener(null)
        } else {
            binding.toolbar.setUpNavigation(this)
        }

        val valueFormatter = TouristTileValueFormatter(this, quantityFormatter) {
            unitSystemProvider.value
        }

        val contentManager = TouristTileContentManager(this, valueFormatter)

        heroTileManager = TouristHeroTileManager(
            binding,
            contentManager,
            onStepsResetClicked = { viewModel.resetSteps() },
            // The STOPWATCH tile runs inline; the row's three buttons are its whole control surface.
            onStopwatchToggleClicked = { viewModel.toggleStopwatch() },
            onStopwatchResetClicked = { viewModel.resetStopwatch() },
            onStopwatchOpenClicked = { actionsManager.launchStopwatch() },
            onWaypointSaveClicked = { saveSpot() },
            onWaypointListClicked = { showSavedSpots() },
            onSunLightsClicked = { actionsManager.launchLights() },
        )
        actionsManager = TouristActionsManager(this)
        setupToolbarMenu()
        permissionManager = TouristPermissionManager(this, binding) { permissionLauncher.launch(it) }
        setupSavedSpots(valueFormatter)

        secondaryTilesAdapter = TouristSecondaryTilesAdapter(contentManager) { tileType ->
            viewModel.selectTile(tileType)
        }

        binding.rvSecondaryTiles.layoutManager = GridLayoutManager(this, SECONDARY_TILE_SPAN_COUNT)
        binding.rvSecondaryTiles.adapter = secondaryTilesAdapter
        // Tiles are re-bound on every telemetry emission; the default change animation cross-fades each
        // one and reads as a once-per-second blink that also keeps the GPU busy.
        (binding.rvSecondaryTiles.itemAnimator as? SimpleItemAnimator)?.supportsChangeAnimations = false

        binding.programShortcuts.btnProgramLights.setOnClickListener {
            startActivity(Intent(this, LightsActivity::class.java))
        }
        binding.programShortcuts.btnProgramStopwatch.setOnClickListener {
            startActivity(StopwatchActivity.createIntent(this))
        }
        binding.programShortcuts.btnProgramSettings.setOnClickListener {
            startActivity(Intent(this, SettingsActivity::class.java))
        }

        binding.btnOpenMap.setOnClickListener {
            val state = viewModel.state.value
            actionsManager.openMap(state.latitude, state.longitude)
        }

        binding.btnShareLocation.setOnClickListener {
            val state = viewModel.state.value
            actionsManager.shareLocation(state.latitude, state.longitude)
        }

        binding.btnSaveSpot.setOnClickListener { saveSpot() }

        tripResetDialogManager = TouristTripResetDialogManager(this, valueFormatter)
        binding.btnResetTrip.setOnClickListener { viewModel.requestTripReset() }
        binding.btnHikeLog.setOnClickListener { actionsManager.launchHikeLog() }
        binding.btnHiddenTilesFooter.setOnClickListener { actionsManager.launchTileCustomization() }

        // The dashboard is the phone start screen, so the distress signal stays one tap away.
        binding.btnSos.setOnClickListener { actionsManager.launchSos() }

        binding.cardHeroTile.setOnClickListener {
            val state = viewModel.state.value
            when (state.focusedTile) {
                TouristTileType.COORDINATES -> actionsManager.copyCoordinates(state.latitude, state.longitude)
                // The COUNTER tile opens its own screen; the STOPWATCH tile is a stopwatch itself.
                TouristTileType.COUNTER -> actionsManager.launchCounter()
                TouristTileType.TRIP_DISTANCE -> actionsManager.launchHikeLog()
                else -> Unit
            }
        }
    }

    override fun observeData() {
        collectOnLifecycle(viewModel.state) {
            renderDashboard()
        }
        // The GYROSCOPE tile's box turns at sensor rate on its own stream; collecting it only while the
        // screen is started keeps the sensors registered only while the dashboard is open.
        collectOnLifecycle(viewModel.attitude) { reading ->
            heroTileManager.bindAttitude(reading)
        }
        // The measurement system can flip while this screen is open, and every tile's unit depends on
        // it, so the same state is re-bound rather than waiting for the next telemetry emission.
        collectOnLifecycle(unitSystemProvider.current) {
            renderDashboard()
        }
        collectOnLifecycle(viewModel.spotEvents) { result ->
            spotFeedbackManager.render(result, binding.root)
        }
        collectOnLifecycle(viewModel.tripResetEvents) { event ->
            tripResetDialogManager.render(event, binding.root, tripResetCallbacks)
        }
        collectOnLifecycle(viewModel.savedSpots) { snapshot ->
            savedSpotsSheetManager.update(snapshot, viewModel.state.value)
        }
    }

    /** FMSAND-5665: the save, list, rename and delete wiring; every decision is the ViewModel's. */
    private fun setupSavedSpots(valueFormatter: TouristTileValueFormatter) {
        spotDialogsManager = TouristSpotDialogsManager(this)
        savedSpotsSheetManager = TouristSavedSpotsSheetManager(
            this,
            valueFormatter,
            actionsManager,
            object : TouristSavedSpotsSheetManager.Callbacks {
                override fun onSelect(id: String) = viewModel.selectSpot(id)
                override fun onRename(spot: SavedSpot) = renameSpot(spot)
                override fun onDelete(spot: SavedSpot) =
                    spotDialogsManager.confirmDelete(spot.label) { viewModel.deleteSpot(spot.id) }
            },
        )
        spotFeedbackManager = TouristSpotFeedbackManager(
            permissionManager,
            onRename = { renameSpot(it) },
            onManage = { showSavedSpots() },
        )
    }

    private fun saveSpot() {
        Timber.d("TOURST-0203: save spot")
        viewModel.saveSpot(spotDialogsManager.timeLabel())
    }

    private fun renameSpot(spot: SavedSpot) {
        spotDialogsManager.showLabel(spot.label) { viewModel.renameSpot(spot.id, it) }
    }

    private fun showSavedSpots() {
        savedSpotsSheetManager.show(viewModel.savedSpots.value, viewModel.state.value)
    }

    override fun onDestroy() {
        if (::savedSpotsSheetManager.isInitialized) savedSpotsSheetManager.dismiss()
        if (::spotDialogsManager.isInitialized) spotDialogsManager.dismiss()
        if (::tripResetDialogManager.isInitialized) tripResetDialogManager.dismiss()
        super.onDestroy()
    }

    private fun setupToolbarMenu() {
        val helpTarget = HelpUi.targetFor(this, null)
        binding.toolbar.inflateMenu(R.menu.menu_tourist_info)
        if (helpTarget != null && binding.toolbar.menu.findItem(R.id.action_help) == null) {
            binding.toolbar.inflateMenu(R.menu.menu_help)
        }
        binding.toolbar.barIconTint?.let { tint ->
            listOf(R.id.action_customize_tiles, R.id.action_help).forEach { itemId ->
                binding.toolbar.menu.findItem(itemId)?.let { item ->
                    MenuItemCompat.setIconTintList(item, tint)
                }
            }
        }
        binding.toolbar.setOnMenuItemClickListener { item ->
            when (item.itemId) {
                R.id.action_customize_tiles -> {
                    actionsManager.launchTileCustomization()
                    true
                }
                R.id.action_help -> {
                    helpTarget?.let { HelpLauncher.open(this, it) }
                    helpTarget != null
                }
                else -> false
            }
        }
    }

    private fun renderDashboard() {
        val state = viewModel.state.value
        heroTileManager.bind(state, this)
        secondaryTilesAdapter.updateState(state)
        permissionManager.bind(state)
        binding.btnHiddenTilesFooter.isVisible = state.hiddenTilesCount > 0
        if (state.hiddenTilesCount > 0) {
            binding.btnHiddenTilesFooter.text = resources.getQuantityString(
                R.plurals.tourist_hidden_tiles_footer,
                state.hiddenTilesCount,
                state.hiddenTilesCount,
            )
        }
    }

    // A grant changed in system settings, or a dialog that can no longer be shown, returns through here.
    override fun onResumeWithViews() {
        permissionManager.invalidate()
        viewModel.refreshPermissions()
        renderDashboard()
    }

    private fun isLauncherEntry(launchIntent: Intent?): Boolean {
        if (launchIntent == null) return false
        if (launchIntent.action == Intent.ACTION_MAIN && launchIntent.hasCategory(Intent.CATEGORY_LAUNCHER)) {
            return true
        }
        return launchIntent.component?.className == LAUNCHER_ALIAS_CLASS_NAME
    }

    companion object {
        private const val SECONDARY_TILE_SPAN_COUNT = 2
        private const val LAUNCHER_ALIAS_CLASS_NAME = "com.sza.tourist.MainActivity"

        fun createIntent(context: android.content.Context): android.content.Intent =
            android.content.Intent(context, TouristInfoActivity::class.java)
    }
}

package com.sza.tourist.ui.tourist

import android.content.Intent
import android.os.Bundle
import androidx.activity.result.contract.ActivityResultContracts
import androidx.activity.viewModels
import androidx.recyclerview.widget.GridLayoutManager
import androidx.recyclerview.widget.SimpleItemAnimator
import com.sza.tourist.core.format.QuantityFormatter
import com.sza.tourist.core.ui.BaseActivity
import com.sza.tourist.databinding.ActivityTouristInfoBinding
import com.sza.tourist.domain.model.tourist.TouristTileType
import com.sza.tourist.domain.unit.UnitSystemProvider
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
import com.sza.tourist.ui.tourist.helpers.TouristSecondaryTilesAdapter
import com.sza.tourist.ui.tourist.helpers.TouristTileContentManager
import com.sza.tourist.ui.tourist.helpers.TouristTileValueFormatter
import com.sza.tourist.utils.applySystemBarInsetPadding
import com.sza.tourist.utils.collectOnLifecycle
import dagger.hilt.android.AndroidEntryPoint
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
            onResetClicked = { focusedTile -> viewModel.resetFor(focusedTile) },
            // The STOPWATCH tile runs inline; the row's three buttons are its whole control surface.
            onStopwatchToggleClicked = { viewModel.toggleStopwatch() },
            onStopwatchResetClicked = { viewModel.resetStopwatch() },
            onStopwatchOpenClicked = { actionsManager.launchStopwatch() },
        )
        actionsManager = TouristActionsManager(this)
        permissionManager = TouristPermissionManager(this, binding) { permissionLauncher.launch(it) }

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

        binding.btnResetTrip.setOnClickListener { viewModel.resetFor(viewModel.state.value.focusedTile) }

        // The dashboard is the phone start screen, so the distress signal stays one tap away.
        binding.btnSos.setOnClickListener { actionsManager.launchSos() }

        binding.cardHeroTile.setOnClickListener {
            val state = viewModel.state.value
            when (state.focusedTile) {
                TouristTileType.COORDINATES -> actionsManager.copyCoordinates(state.latitude, state.longitude)
                // The COUNTER tile opens its own screen; the STOPWATCH tile is a stopwatch itself.
                TouristTileType.COUNTER -> actionsManager.launchCounter()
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
    }

    private fun renderDashboard() {
        val state = viewModel.state.value
        heroTileManager.bind(state, this)
        secondaryTilesAdapter.updateState(state)
        permissionManager.bind(state)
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

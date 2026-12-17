package com.sza.tourist.wear

import android.content.Intent
import android.content.pm.ActivityInfo
import android.content.pm.PackageManager
import android.os.BadParcelableException
import android.os.Build
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.BackHandler
import androidx.activity.compose.LocalOnBackPressedDispatcherOwner
import androidx.activity.compose.setContent
import androidx.annotation.StringRes
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.hilt.navigation.compose.hiltViewModel
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.compose.LocalLifecycleOwner
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.lifecycle.lifecycleScope
import androidx.lifecycle.repeatOnLifecycle
import androidx.navigation.NavGraphBuilder
import androidx.navigation.NavHostController
import androidx.navigation.compose.currentBackStackEntryAsState
import androidx.wear.compose.navigation.SwipeDismissableNavHost
import androidx.wear.compose.navigation.composable
import androidx.wear.compose.navigation.rememberSwipeDismissableNavController
import com.sza.tourist.wear.core.util.WearUnitDateTimeFormatter
import com.sza.tourist.wear.data.onboarding.WearInstallInfoReader
import com.sza.tourist.wear.domain.capability.WearRestrictedCapabilities
import com.sza.tourist.wear.domain.model.UnitSystem
import com.sza.tourist.wear.domain.model.WearBackground
import com.sza.tourist.wear.domain.model.WearColorScheme
import com.sza.tourist.wear.domain.model.WearLaunchTarget
import com.sza.tourist.wear.domain.model.readWearLaunchTarget
import com.sza.tourist.wear.domain.model.readWearScreenOffRequest
import com.sza.tourist.wear.domain.repository.WearInteractiveStateRepository
import com.sza.tourist.wear.domain.repository.WearPreferencesRepository
import com.sza.tourist.wear.domain.repository.WearStopwatchSessionRepository
import com.sza.tourist.wear.domain.usecase.BuildWearOnboardingStepsUseCase
import com.sza.tourist.wear.domain.usecase.RecordLastUsedAppUseCase
import com.sza.tourist.wear.domain.usecase.ResolveWearBackgroundUseCase
import com.sza.tourist.wear.domain.usecase.ResolveWearLaunchAddressUseCase
import com.sza.tourist.wear.ui.apps.AppsScreen
import com.sza.tourist.wear.ui.apps.about.WearAboutScreen
import com.sza.tourist.wear.ui.apps.sos.SosScreen
import com.sza.tourist.wear.ui.apps.stopwatch.WearStopwatchScreen
import com.sza.tourist.wear.ui.apps.tourist.TouristScreen
import com.sza.tourist.wear.ui.apps.tourist.TouristViewModel
import com.sza.tourist.wear.ui.apps.tourist.counter.TouristCounterScreen
import com.sza.tourist.wear.ui.apps.tourist.spots.TouristSpotsScreen
import com.sza.tourist.wear.ui.apps.waterflashlight.WaterFlashlightScreen
import com.sza.tourist.wear.ui.battery.WearBatteryStatusScreen
import com.sza.tourist.wear.ui.brand.BrandFrameScreen
import com.sza.tourist.wear.ui.common.KeepScreenOnEffect
import com.sza.tourist.wear.ui.common.LocalWearDateTimeFormatter
import com.sza.tourist.wear.ui.common.LocalWearListPositions
import com.sza.tourist.wear.ui.common.LocalWearRotaryFocusStack
import com.sza.tourist.wear.ui.common.LocalWearUnitSystem
import com.sza.tourist.wear.ui.common.LocalWearWallpaperState
import com.sza.tourist.wear.ui.common.PowerPolicyLevel
import com.sza.tourist.wear.ui.common.WearBackAffordance
import com.sza.tourist.wear.ui.common.WearBackAffordanceRole
import com.sza.tourist.wear.ui.common.WearDimOverlay
import com.sza.tourist.wear.ui.common.WearListPositionStore
import com.sza.tourist.wear.ui.common.WearPowerPolicy
import com.sza.tourist.wear.ui.common.WearRotaryFocusStack
import com.sza.tourist.wear.ui.common.WearScreenOffAffordance
import com.sza.tourist.wear.ui.common.WearWallpaperState
import com.sza.tourist.wear.ui.common.findActivity
import com.sza.tourist.wear.ui.common.rememberCloseAppAction
import com.sza.tourist.wear.ui.common.rememberMinimizeAppAction
import com.sza.tourist.wear.ui.common.wearBackAffordanceInset
import com.sza.tourist.wear.ui.navigation.WearLaunchRoutes
import com.sza.tourist.wear.ui.navigation.WearRoutes
import com.sza.tourist.wear.ui.onboarding.WearOnboardingEntry
import com.sza.tourist.wear.ui.onboarding.WearOnboardingScreen
import com.sza.tourist.wear.ui.settings.OtherSettingsScreen
import com.sza.tourist.wear.ui.settings.PermissionsSettingsScreen
import com.sza.tourist.wear.ui.settings.ScreenSettingsScreen
import com.sza.tourist.wear.ui.settings.SettingsRoutes
import com.sza.tourist.wear.ui.settings.SettingsScreen
import com.sza.tourist.wear.ui.theme.WearAppTheme
import dagger.hilt.android.AndroidEntryPoint
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.filterNotNull
import kotlinx.coroutines.flow.map
import kotlinx.coroutines.launch
import timber.log.Timber
import javax.inject.Inject

/**
 * S1955: the launch-intent wiring, handed down as one thing.
 *
 * The three are useless apart - a resolver with nothing pending resolves nothing, and clearing without
 * both cannot be ordered after the navigation - so they travel together rather than as three parameters
 * repeated at every level between the Activity and the navigation host.
 */
data class WearLaunchEntry(
    val resolveAddress: ResolveWearLaunchAddressUseCase,
    val pendingTarget: StateFlow<WearLaunchTarget?>,
    /** Takes the target it handled, so a newer one that arrived mid-resolution is not cleared unhandled. */
    val onHandled: (WearLaunchTarget) -> Unit,
    /** S4018: the watch face's screen-off button asked for the dark sheet and it is not raised yet. */
    val screenOffRequested: StateFlow<Boolean>,
    val onScreenOffHandled: () -> Unit,
)

private val SETTINGS_ROUTES = setOf(
    WearRoutes.SETTINGS,
    SettingsRoutes.SCREEN,
    SettingsRoutes.OTHER,
    SettingsRoutes.PERMISSIONS,
    SettingsRoutes.ABOUT
)

/**
 * The only Activity of the watch app, and the composition root of its Compose UI.
 *
 * It is exported: the stopwatch's ongoing-activity notification, the phone's SOS start and a launcher tap
 * all enter here, and the first two name a destination in the intent (see [WearLaunchTarget]).
 *
 * Trimmed from FastMediaSorter's composition root: the test-launch override and the stream, file and tile
 * entrances belong to surfaces this product does not carry. The cold-start brand frame (S1981), first-run
 * onboarding walk (S3186, S3225, S4731), keep-screen-on hold (S2095), auto-rotation effect (S4102),
 * watch colour schemes (S2522 / TOURST-0139), and Settings subtree (S2094, S2468, S3226) are carried here.
 *
 * S0065 / TOURST-0130: the rim controls are drawn by the route that carries them - exit (or minimize while
 * a stopwatch runs) and home sleep on the program list, back and screen-off on the dashboard (while its
 * touch lock is off), the counter and Settings subtree - see [WithRimAffordance]. Tapping screen-off raises
 * [WearDimOverlay] over the navigation host (S3098, S4139). Opening any kit program records it for the
 * home list's last-program row (S3116).
 *
 * TOURST-0128: carries the S2000 watch app backdrop via [LocalWearWallpaperState] and pauses motion in
 * ambient / screen-off via [WearInteractiveStateRepository].
 */
@AndroidEntryPoint
class MainActivity : ComponentActivity() {

    @Inject lateinit var preferencesRepository: WearPreferencesRepository

    // S3186: the first-run walk reads which permissions this edition declares and whether this is the
    // first install at all - an update over a used install goes straight to the app.
    @Inject lateinit var installInfo: WearInstallInfoReader

    @Inject lateinit var buildOnboardingSteps: BuildWearOnboardingStepsUseCase

    // S1955: an outside caller names its target in the launch intent, and resolving it asks the
    // capabilities, so a destination this build withholds does not resolve.
    @Inject lateinit var resolveLaunchAddress: ResolveWearLaunchAddressUseCase

    // S2000: injected here and handed down so the navigation host publishes one backdrop state for
    // every screen that renders through WearScreenScaffold.
    @Inject lateinit var resolveBackground: ResolveWearBackgroundUseCase

    // S0020 / TOURST-0128: stops the backdrop animation when the watch enters ambient or screen-off.
    @Inject lateinit var interactiveStateRepository: WearInteractiveStateRepository

    @Inject lateinit var capabilities: WearRestrictedCapabilities

    // S3116: the host is where a kit program is seen to open, whichever entrance was used, so it is
    // where the home list's last-opened program is recorded (strategic ADR-1).
    @Inject lateinit var recordLastUsedApp: RecordLastUsedAppUseCase

    // S3555 / TOURST-0130: the home rim control switches from Close to Minimize while a stopwatch runs.
    @Inject lateinit var stopwatchSession: WearStopwatchSessionRepository

    // S2543: list positions outlive the screens that produced them, so the store is held by the process
    // and handed to composition here - a screen popped off the back stack takes its own state with it.
    @Inject lateinit var listPositions: WearListPositionStore

    // S2795: handed to composition here because every screen that shows a time needs it, and one shared
    // instance keeps every surface on the same patterns.
    @Inject lateinit var dateTimeFormatter: WearUnitDateTimeFormatter

    /**
     * S1955: what this launch asked to open, until the navigation host has opened it.
     *
     * Held here rather than read inside the host because the host is not composed yet when the intent
     * arrives on a cold start.
     */
    private val pendingLaunchTarget = MutableStateFlow<WearLaunchTarget?>(null)

    /** S4018: held for the same reason as [pendingLaunchTarget] - the host that raises the sheet comes later. */
    private val pendingScreenOff = MutableStateFlow(false)

    override fun onCreate(savedInstanceState: Bundle?) {
        // TOURST-0147 (FastMediaSorter S4950): the launch theme's splash picture is for the starting
        // window only. The theme has to be replaced before the window is created, or the icon would stay
        // behind the app UI.
        setTheme(R.style.Theme_TouristWear)
        super.onCreate(savedInstanceState)

        Timber.d("MainActivity created")

        // Only on a genuine start: a recreation re-delivers the same intent, and the module's
        // configChanges does not cover a locale, font-scale or density change, so re-reading it here
        // would replay the jump the user already took - and again on every restore from Recents.
        if (savedInstanceState == null) {
            pendingLaunchTarget.value = launchTargetFrom(intent)
            pendingScreenOff.value = screenOffRequestedBy(intent)
        }

        setContent {
            // S2763: one rotary stack for the whole watch UI. It has to span the screen and everything
            // drawn over it - dialogs, the action cloud - or each side would believe it owns the crown.
            val rotaryFocus = remember { WearRotaryFocusStack() }
            // S2795: collected above every screen, because the measurement system decides the clock
            // format on surfaces that share nothing else. A push from the phone lands here and
            // recomposes all of them.
            val units by preferencesRepository.unitSystem
                .collectAsStateWithLifecycle(initialValue = UnitSystem.DEFAULT)
            CompositionLocalProvider(
                LocalWearUnitSystem provides units,
                LocalWearListPositions provides listPositions,
                LocalWearRotaryFocusStack provides rotaryFocus,
                LocalWearDateTimeFormatter provides dateTimeFormatter
            ) {
                val onboardingNeeded = remember {
                    preferencesRepository.onboardingCompleted.map { completed ->
                        !completed && installInfo.isFreshInstall
                    }
                }
                WearApp(
                    onboarding = WearOnboardingEntry(
                        needed = onboardingNeeded,
                        steps = { buildOnboardingSteps(installInfo.declaredPermissions, Build.VERSION.SDK_INT) },
                        onFinished = {
                            lifecycleScope.launch { preferencesRepository.setOnboardingCompleted(true) }
                        }
                    ),
                    keepScreenAwakeOutsidePlayers = preferencesRepository.keepScreenAwakeOutsidePlayers,
                    isAutoRotationEnabled = preferencesRepository.isAutoRotationEnabled,
                    colorScheme = preferencesRepository.colorScheme,
                    capabilities = capabilities,
                    resolveBackground = resolveBackground,
                    interactiveStateRepository = interactiveStateRepository,
                    recordLastUsedApp = recordLastUsedApp,
                    stopwatchSession = stopwatchSession,
                    launchEntry = WearLaunchEntry(
                        resolveAddress = resolveLaunchAddress,
                        pendingTarget = pendingLaunchTarget,
                        onHandled = { handled -> pendingLaunchTarget.compareAndSet(handled, null) },
                        screenOffRequested = pendingScreenOff,
                        onScreenOffHandled = { pendingScreenOff.value = false }
                    )
                )
            }
        }
    }

    /**
     * S1955: a launch delivered while this Activity is already in front arrives here, not in [onCreate].
     *
     * `setIntent` keeps `getIntent()` agreeing with what was just handled, so anything later reading the
     * Activity's intent sees the target the user actually named rather than the one that started it.
     */
    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        // Only overwrite with a real target: tapping the launcher icon while a target is still waiting
        // delivers a bare MAIN intent, and that must not erase it.
        launchTargetFrom(intent)?.let { pendingLaunchTarget.value = it }
        if (screenOffRequestedBy(intent)) pendingScreenOff.value = true
    }

    /**
     * Reads the launch target, or nothing when the extras cannot be read.
     *
     * Reading one extra unparcels the whole bundle, and this Activity is exported, so a malformed bundle
     * from any app on the watch would otherwise take the process down before the first frame. Treating it
     * as "no target was named" is the same outcome as an ordinary launch, which is the safe answer.
     */
    private fun launchTargetFrom(intent: Intent): WearLaunchTarget? = try {
        readWearLaunchTarget(intent)
    } catch (e: BadParcelableException) {
        Timber.w(e, "Unreadable launch intent extras - treating as a plain launch")
        null
    }

    /** Same guard as [launchTargetFrom]: an unreadable bundle is an ordinary launch, not a dark sheet. */
    private fun screenOffRequestedBy(intent: Intent): Boolean = try {
        readWearScreenOffRequest(intent)
    } catch (e: BadParcelableException) {
        Timber.w(e, "Unreadable launch intent extras - no screen-off request")
        false
    }
}

@Composable
fun WearApp(
    onboarding: WearOnboardingEntry,
    keepScreenAwakeOutsidePlayers: Flow<Boolean>,
    isAutoRotationEnabled: Flow<Boolean>,
    colorScheme: Flow<WearColorScheme>,
    capabilities: WearRestrictedCapabilities,
    resolveBackground: ResolveWearBackgroundUseCase,
    interactiveStateRepository: WearInteractiveStateRepository,
    recordLastUsedApp: RecordLastUsedAppUseCase,
    stopwatchSession: WearStopwatchSessionRepository,
    // S1955: read-only here and cleared through the callback, so the one writer stays the Activity.
    launchEntry: WearLaunchEntry
) {
    // S2522: the default here is shown only until DataStore answers, and nothing themed is drawn in
    // that window - WearApp opens on the brand frame, which outlives the read.
    val scheme by colorScheme.collectAsStateWithLifecycle(initialValue = WearColorScheme.DEFAULT)
    WearAppTheme(scheme = scheme) {
        AutoRotationEffect(isAutoRotationEnabled = isAutoRotationEnabled)
        val keepAwake by keepScreenAwakeOutsidePlayers.collectAsStateWithLifecycle(initialValue = false)
        // S2095 / S2536: sits above the brand frame, onboarding walk and navigation host so the screen stays
        // awake across every surface when enabled, and stands down under PowerPolicyLevel.SAVING.
        KeepScreenOnEffect(enabled = keepAwake && WearPowerPolicy.level != PowerPolicyLevel.SAVING)
        // S1981: scoped to this composable, not `rememberSaveable` or persistent storage - it
        // resets only when `WearApp` itself is recreated (a cold start), never on backgrounding/
        // foregrounding or in-app navigation back to Home (strategic 6 item 4).
        // S4018: a launch that asked for the dark sheet skips the lit animation in front of it.
        var showBrandFrame by remember { mutableStateOf(!launchEntry.screenOffRequested.value) }
        // S3186: null until the store answers - neither the walk nor the app is drawn on a guess.
        val onboardingNeeded by onboarding.needed.collectAsStateWithLifecycle<Boolean?>(initialValue = null)
        // Local latch: the stored flag is written asynchronously, and the walk must not reappear for
        // the frames between the last tap and the store's next emission.
        var onboardingFinished by remember { mutableStateOf(false) }
        val steps = remember { onboarding.steps() }

        if (showBrandFrame) {
            BrandFrameScreen(onTimeout = { showBrandFrame = false })
        } else if (onboardingNeeded == null) {
            Unit
        } else if (onboardingNeeded == true && !onboardingFinished) {
            WearOnboardingScreen(
                steps = steps,
                onFinished = {
                    onboardingFinished = true
                    onboarding.onFinished()
                }
            )
        } else {
            MainNavigation(
                capabilities = capabilities,
                resolveBackground = resolveBackground,
                interactiveStateRepository = interactiveStateRepository,
                recordLastUsedApp = recordLastUsedApp,
                stopwatchSession = stopwatchSession,
                launchEntry = launchEntry,
            )
        }
    }
}

/**
 * S4018: raises the dark sheet once per screen-off request from the watch face, then clears the request.
 *
 * Waits for the first route: on a cold start the navigation host has no destination yet, and the route
 * settling a frame later would lift a sheet raised before it.
 */
@Composable
private fun ScreenOffRequestEffect(launchEntry: WearLaunchEntry, currentRoute: String?, onDim: () -> Unit) {
    val screenOffRequested by launchEntry.screenOffRequested.collectAsStateWithLifecycle()
    LaunchedEffect(screenOffRequested, currentRoute) {
        if (screenOffRequested && currentRoute != null) {
            onDim()
            launchEntry.onScreenOffHandled()
        }
    }
}

@Composable
private fun AutoRotationEffect(isAutoRotationEnabled: Flow<Boolean>) {
    val context = LocalContext.current
    val autoRotate by isAutoRotationEnabled.collectAsStateWithLifecycle(initialValue = false)
    DisposableEffect(autoRotate) {
        val activity = context.findActivity()
        val hasAccelerometer = context.packageManager.hasSystemFeature(PackageManager.FEATURE_SENSOR_ACCELEROMETER)
        if (hasAccelerometer && activity != null) {
            activity.requestedOrientation = if (autoRotate) {
                ActivityInfo.SCREEN_ORIENTATION_SENSOR
            } else {
                ActivityInfo.SCREEN_ORIENTATION_LOCKED
            }
        }
        onDispose {}
    }
}

@Composable
fun MainNavigation(
    capabilities: WearRestrictedCapabilities,
    resolveBackground: ResolveWearBackgroundUseCase,
    interactiveStateRepository: WearInteractiveStateRepository,
    recordLastUsedApp: RecordLastUsedAppUseCase,
    stopwatchSession: WearStopwatchSessionRepository,
    launchEntry: WearLaunchEntry,
) {
    val navController = rememberSwipeDismissableNavController()

    OpenLaunchTargetEffect(navController = navController, launchEntry = launchEntry)

    val currentRoute = navController.currentBackStackEntryAsState().value?.destination?.route

    RecordLastUsedAppEffect(currentRoute = currentRoute, recordLastUsedApp = recordLastUsedApp)

    // S2097 - When on WearRoutes.HOME (root destination), intercept Back press to call moveTaskToBack(true)
    // instead of finishing the Activity and overshooting into developer options or settings.
    BackHandler(enabled = currentRoute == WearRoutes.HOME) {
        (navController.context as? android.app.Activity)?.moveTaskToBack(true)
    }

    // S1975 / S2472: resolved here, not inside the route block, so the actions are not rebuilt on recomposition.
    val closeApp = rememberCloseAppAction()
    val minimizeApp = rememberMinimizeAppAction()
    val stopwatchState by stopwatchSession.session.collectAsStateWithLifecycle()
    val isStopwatchRunning = stopwatchState.anyRunning

    // S3098: the screen-off sheet belongs to the navigation host. Clearing on route change ensures an
    // external launch (e.g. SOS from the phone or ongoing stopwatch tap) is never hidden under it.
    var dimmed by rememberSaveable { mutableStateOf(false) }
    LaunchedEffect(currentRoute) { dimmed = false }
    // S4018: declared after the clearing effect so that, in the frame a route settles, the sheet the watch
    // face asked for is raised after the route change lifted any older one - not lifted by it.
    ScreenOffRequestEffect(
        launchEntry = launchEntry,
        currentRoute = currentRoute,
        onDim = { dimmed = true }
    )

    val lifecycleState by LocalLifecycleOwner.current.lifecycle.currentStateFlow
        .collectAsStateWithLifecycle()
    val interactiveFlow = remember(interactiveStateRepository) {
        interactiveStateRepository.observeInteractive()
    }
    val isInteractive by interactiveFlow.collectAsStateWithLifecycle(initialValue = true)
    val backgroundFlow = remember(resolveBackground) { resolveBackground() }
    val background by backgroundFlow.collectAsStateWithLifecycle(initialValue = WearBackground.None)
    val showWallpaper = showsWallpaper(currentRoute)
    val isResumed = lifecycleState.isAtLeast(Lifecycle.State.RESUMED) && isInteractive && !dimmed

    CompositionLocalProvider(
        LocalWearWallpaperState provides WearWallpaperState(
            background = background,
            showsWallpaper = showWallpaper,
            isResumed = isResumed
        )
    ) {
        Box(
            modifier = Modifier
                .fillMaxSize()
                .background(Color.Black)
        ) {
            SwipeDismissableNavHost(
                navController = navController,
                startDestination = WearRoutes.HOME,
            ) {
                composable(WearRoutes.HOME) {
                    // S1975 / S2472 / S4532: the left rim closes the app when idle or minimizes while a
                    // stopwatch ongoing activity is running; the right rim sends the app to the background.
                    WithRimAffordance(
                        role = if (isStopwatchRunning) {
                            WearBackAffordanceRole.Minimize
                        } else {
                            WearBackAffordanceRole.Close
                        },
                        onClick = if (isStopwatchRunning) minimizeApp else closeApp,
                        endAction = minimizeApp,
                        endLabelRes = R.string.wear_minimize_to_background,
                    ) {
                        AppsScreen(navController = navController)
                    }
                }

                programRoutes(
                    navController = navController,
                    capabilities = capabilities,
                    dimmed = dimmed,
                    onDim = { dimmed = true },
                )

                settingsRoutes(
                    navController = navController,
                    dimmed = dimmed,
                    onDim = { dimmed = true },
                )
            }

            // S3098: drawn last so the dark sheet covers the screen and both rim controls; a control left
            // glowing over a dark screen is the one thing this mode exists to remove.
            if (dimmed) {
                WearDimOverlay(onExit = { dimmed = false })
            }
        }
    }
}

private fun showsWallpaper(route: String?): Boolean =
    route != null && route !in SETTINGS_ROUTES

/**
 * S3116: records the kit program whenever the navigation host lands on its route, regardless of
 * whether it was opened from the program list, the last-program row, an ongoing notification or an
 * external launch intent.
 */
@Composable
private fun RecordLastUsedAppEffect(
    currentRoute: String?,
    recordLastUsedApp: RecordLastUsedAppUseCase,
) {
    LaunchedEffect(currentRoute) {
        val program = currentRoute?.let(WearLaunchRoutes::appIdForRoute) ?: return@LaunchedEffect
        recordLastUsedApp(program)
    }
}

/**
 * S1955: opens the destination an outside caller named, once the host is on screen.
 *
 * The waiting is the point: a notification tap or the phone's SOS start launches a cold process, and the
 * target has to outlive the first composition rather than be read where it arrives.
 *
 * A null resolution navigates nowhere. The target is one this build does not offer, and leaving the user
 * on the start destination is a better answer than jumping at a screen with nothing behind it
 * (strategic §5.2).
 */
@Composable
private fun OpenLaunchTargetEffect(
    navController: NavHostController,
    launchEntry: WearLaunchEntry,
) {
    val lifecycleOwner = LocalLifecycleOwner.current
    LaunchedEffect(navController) {
        lifecycleOwner.lifecycle.repeatOnLifecycle(Lifecycle.State.STARTED) {
            launchEntry.pendingTarget.filterNotNull().collect { target ->
                when (val address = launchEntry.resolveAddress(target)) {
                    // The whole path is otherwise silent: a withheld destination and an ordinary launch
                    // look identical from outside the process.
                    null -> Timber.w("Launch target does not resolve in this build, staying put: %s", target)
                    else -> navigateGuarded(navController, WearLaunchRoutes.routeFor(address))
                }
                // Cleared even when nothing resolved, so the jump cannot be replayed.
                launchEntry.onHandled(target)
            }
        }
    }
}

/**
 * Navigates to [route], or logs it when the graph does not carry it.
 *
 * This entry point is reachable from outside the app, so an address the graph cannot serve must not take
 * the process down. Staying on the current screen is the same safe outcome as a target that does not
 * resolve. `launchSingleTop` covers the case of the very same address arriving twice.
 */
private fun navigateGuarded(navController: NavHostController, route: String) {
    try {
        navController.navigate(route) { launchSingleTop = true }
    } catch (e: IllegalArgumentException) {
        Timber.w(e, "Launch route is not in the navigation graph: %s", route)
    }
}

/**
 * One screen of the watch with the left-rim control and optional right-rim moon control standing over it
 * (S2472, S1975, S3098).
 *
 * The controls are declared AFTER the screen, and that order is the whole of whether they work: siblings of
 * a Box are hit-tested back to front, so a full-size scrolling list declared after the control would take
 * every pointer over it and leave the glyph drawn and dead.
 *
 * Which routes carry rim controls is FastMediaSorter's own answer, read from its host: the program list
 * carries exit/minimize and home sleep, the dashboard, counter and About carry back and screen-off, and
 * three routes carry none. The stopwatch keeps its regions to the screen edge, and an affordance over one
 * takes a tap meant for a participant. The water flashlight exists to have no touch target, and a control
 * there would hand a wet wrist the exit the program withholds. SOS has no touch target while the signal
 * runs. Each of the three keeps its own exit rule.
 *
 * @param visible false while the screen itself withholds touch (the dashboard lock) or while dimmed.
 */
@Composable
private fun WithRimAffordance(
    role: WearBackAffordanceRole,
    onClick: () -> Unit,
    visible: Boolean = true,
    endAction: (() -> Unit)? = null,
    @StringRes endLabelRes: Int = R.string.wear_screen_off,
    content: @Composable () -> Unit,
) {
    Box(modifier = Modifier.fillMaxSize()) {
        content()
        if (visible) {
            WearBackAffordance(
                role = role,
                onClick = onClick,
                modifier = Modifier
                    .align(Alignment.CenterStart)
                    .padding(start = wearBackAffordanceInset())
            )
            if (endAction != null) {
                WearScreenOffAffordance(
                    onClick = endAction,
                    labelRes = endLabelRes,
                    modifier = Modifier
                        .align(Alignment.CenterEnd)
                        .padding(end = wearBackAffordanceInset())
                )
            }
        }
    }
}

/**
 * [WithRimAffordance] with the back arrow at the left rim and the screen-off moon at the right rim (S2472,
 * S3098): one screen back through the activity's back dispatcher so that a screen's own `BackHandler` still
 * sees the press, and one tap to blank the screen via [WearDimOverlay].
 */
@Composable
private fun WithBackAffordance(
    navController: NavHostController,
    dimmed: Boolean,
    onDim: () -> Unit,
    visible: Boolean = true,
    content: @Composable () -> Unit,
) {
    val backDispatcher = LocalOnBackPressedDispatcherOwner.current?.onBackPressedDispatcher
    WithRimAffordance(
        role = WearBackAffordanceRole.Back,
        onClick = {
            if (backDispatcher != null) {
                backDispatcher.onBackPressed()
            } else {
                navController.popBackStack()
            }
        },
        visible = visible && !dimmed,
        endAction = onDim,
        endLabelRes = R.string.wear_screen_off,
        content = content,
    )
}

/**
 * The programs of the list. A route a capability withholds is not registered at all (owner decision 4.3,
 * S0008, narrowed by S0064): both editions carry the Tourist dashboard and the screen takeover pair.
 */
private fun NavGraphBuilder.programRoutes(
    navController: NavHostController,
    capabilities: WearRestrictedCapabilities,
    dimmed: Boolean,
    onDim: () -> Unit,
) {
    composable(WearRoutes.STOPWATCH) {
        // S2825: holding the menu control leaves the stopwatch.
        WearStopwatchScreen(onLeave = { navController.popBackStack() })
    }

    // S5265: watch and paired phone battery drain and remaining-time screen.
    composable(WearRoutes.BATTERY_STATUS) {
        WithBackAffordance(
            navController = navController,
            dimmed = dimmed,
            onDim = onDim,
        ) {
            WearBatteryStatusScreen()
        }
    }

    // S2995 / S0064: the dashboard reads steps and location in both editions, and heart rate and body
    // temperature only where offersBodySensorReadings answers true.
    if (capabilities.offersHealthFeatures) {
        // S4185: Tourist and the counter it opens. The counter is reached only from its Tourist tile,
        // so it is registered wherever Tourist is.
        composable(WearRoutes.TOURIST) {
            // S2472 / S3098: the dashboard's touch lock is the one reason this route draws its own rim
            // controls. The lock overlay consumes every touch inside the screen's box, so controls drawn
            // above the whole screen would stay live over a locked dashboard and lift the lock or dim the
            // screen by touch. Both controls are withheld while the lock is on.
            val viewModel: TouristViewModel = hiltViewModel()
            val state by viewModel.uiState.collectAsStateWithLifecycle()
            WithBackAffordance(
                navController = navController,
                dimmed = dimmed,
                onDim = onDim,
                visible = !state.isScreenLocked,
            ) {
                TouristScreen(
                    onLaunchSos = { navigateGuarded(navController, WearRoutes.SOS) },
                    onLaunchStopwatch = { navigateGuarded(navController, WearRoutes.STOPWATCH) },
                    onLaunchCounter = { navigateGuarded(navController, WearRoutes.TOURIST_COUNTER) },
                    onOpenSpots = { navigateGuarded(navController, WearRoutes.TOURIST_SPOTS) },
                    offersBodySensorReadings = capabilities.offersBodySensorReadings,
                    viewModel = viewModel,
                )
            }
        }
        composable(WearRoutes.TOURIST_COUNTER) {
            WithBackAffordance(
                navController = navController,
                dimmed = dimmed,
                onDim = onDim,
            ) {
                TouristCounterScreen()
            }
        }
        composable(WearRoutes.TOURIST_SPOTS) {
            WithBackAffordance(
                navController = navController,
                dimmed = dimmed,
                onDim = onDim,
            ) {
                TouristSpotsScreen()
            }
        }
    }

    // S3362: registered only where the screen takeover is offered. Both programs consume every pointer
    // event on the initial pass, so the route is the last place a build can refuse a screen WO-V3 says a
    // swipe must be able to leave. Owner decision 4.3: both editions offer them.
    if (capabilities.offersScreenTakeoverPrograms) {
        composable(WearRoutes.WATER_FLASHLIGHT) {
            // Leaving is the host's word: the screen knows only that some hardware input arrived, never
            // what to navigate to.
            WaterFlashlightScreen(onLeave = { navController.popBackStack() })
        }

        // S3216: leaving is the host's word here too.
        composable(WearRoutes.SOS) {
            SosScreen(onLeave = { navController.popBackStack() })
        }
    }
}

private fun NavGraphBuilder.settingsRoutes(
    navController: NavHostController,
    dimmed: Boolean,
    onDim: () -> Unit,
) {
    composable(WearRoutes.SETTINGS) {
        WithBackAffordance(
            navController = navController,
            dimmed = dimmed,
            onDim = onDim,
        ) {
            SettingsScreen(navController = navController)
        }
    }

    composable(SettingsRoutes.SCREEN) {
        WithBackAffordance(
            navController = navController,
            dimmed = dimmed,
            onDim = onDim,
        ) {
            ScreenSettingsScreen()
        }
    }

    composable(SettingsRoutes.OTHER) {
        WithBackAffordance(
            navController = navController,
            dimmed = dimmed,
            onDim = onDim,
        ) {
            OtherSettingsScreen()
        }
    }

    composable(SettingsRoutes.PERMISSIONS) {
        WithBackAffordance(
            navController = navController,
            dimmed = dimmed,
            onDim = onDim,
        ) {
            PermissionsSettingsScreen()
        }
    }

    composable(SettingsRoutes.ABOUT) {
        WithBackAffordance(
            navController = navController,
            dimmed = dimmed,
            onDim = onDim,
        ) {
            WearAboutScreen()
        }
    }
}

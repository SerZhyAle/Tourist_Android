package com.sza.tourist.core.ui

import android.content.pm.PackageManager
import android.content.res.Configuration
import android.os.Bundle
import android.os.SystemClock
import android.view.FocusFinder
import android.view.InputDevice
import android.view.KeyEvent
import android.view.MotionEvent
import android.view.View
import android.view.ViewGroup
import android.view.WindowManager
import androidx.activity.enableEdgeToEdge
import androidx.appcompat.app.AppCompatActivity
import androidx.core.view.updatePadding
import androidx.viewbinding.ViewBinding
import com.sza.tourist.BuildConfig
import com.sza.tourist.core.input.GamepadNavIntent
import com.sza.tourist.core.input.GamepadNavigationTranslator
import com.sza.tourist.core.input.TvKeyRouter
import com.sza.tourist.core.input.TvNavAction
import com.sza.tourist.core.theme.ColorThemePrefs
import com.sza.tourist.core.util.AnimationPolicy
import com.sza.tourist.domain.model.AppSettings
import com.sza.tourist.ui.common.ActivityMouseDispatchHelper
import com.sza.tourist.ui.common.findBoundedScrollTarget
import com.sza.tourist.ui.common.input.FocusTargetResolver
import com.sza.tourist.utils.collectOnLifecycle
import com.sza.tourist.utils.tvOverscanInsets
import kotlinx.coroutines.flow.Flow
import timber.log.Timber
import javax.inject.Inject

/**
 * Base Activity providing shared lifecycle, ViewBinding, edge-to-edge, keep-screen-awake,
 * secure-screen flag, and centralized keyboard / D-pad / gamepad / mouse / TV navigation routing.
 *
 * Ported from FastMediaSorter's BaseActivity; only sorter-only host services
 * (GmsAvailabilityChecker, ProgramScreenGuardManager, BackgroundOperationTrackManager,
 * LocaleHelper, and HelpOpenManager) are omitted because Tourist uses its own AppShortcuts/HelpUi
 * seams without per-program off switches.
 */
abstract class BaseActivity<VB : ViewBinding> : AppCompatActivity() {

    @Inject
    lateinit var tvKeyRouter: TvKeyRouter

    // Field-injected: the base class cannot take constructor parameters, and a host must not reference
    // the data layer directly - the manager holds that reference instead.
    @Inject
    lateinit var keepScreenAwakeManager: KeepScreenAwakeManager

    protected val appSettings: Flow<AppSettings> get() = keepScreenAwakeManager.settings

    private var _binding: VB? = null
    protected val binding: VB
        get() = checkNotNull(_binding) { "Binding is only valid between onCreate and onDestroy" }

    abstract fun getViewBinding(): VB
    abstract fun setupViews()
    abstract fun observeData()

    // True once setupViews()/observeData() finished. Required because BaseActivity defers
    // setupViews() to binding.root.post { } so the first frame renders fast - meaning
    // Activity.onResume() can fire BEFORE lateinit managers from setupViews() are initialised.
    private var viewsReady = false
    private var resumePending = false

    // Actions that arrived before setupViews() finished - typically an activity result that the
    // ActivityResultRegistry replays at ON_START of a recreated Activity, before the deferred post.
    private val pendingViewsReadyActions = ArrayDeque<() -> Unit>()

    // One stateful translator per Activity (holds the held-direction repeat counter).
    private val gamepadNavigationTranslator by lazy(LazyThreadSafetyMode.NONE) {
        GamepadNavigationTranslator()
    }

    private val activityMouseDispatchHelper by lazy(LazyThreadSafetyMode.NONE) {
        ActivityMouseDispatchHelper(
            rootViewProvider = { _binding?.root },
            focusedViewProvider = { currentFocus },
            scrollTargetProvider = { getMouseScrollTargetView() },
            onContextClick = { view, x, y -> onMouseContextClick(view, x, y) },
            onMiddleClick = { view -> onMouseMiddleClick(view) },
            onNavigateBack = { view -> onMouseNavigateBack(view) },
            onNavigateForward = { view -> onMouseNavigateForward(view) },
        )
    }

    /**
     * Override to disable shared edge-to-edge setup for activities that handle their own window
     * insets.
     */
    protected open fun shouldEnableEdgeToEdge(): Boolean = true

    /**
     * S5296: override to false on full-bleed surfaces (media players or screens with a full-bleed
     * backdrop that apply [tvOverscanInsets] directly to interactive chrome). On TV devices every
     * other screen gets 5% overscan safe-area padding on [binding.root] so controls stay out of
     * the cropped edge band.
     */
    protected open val applyTvOverscanSafeArea: Boolean = true

    override fun onCreate(savedInstanceState: Bundle?) {
        // Content draws behind system bars; each Activity applies its own WindowInsets padding.
        if (shouldEnableEdgeToEdge()) {
            enableEdgeToEdge()
        }
        super.onCreate(savedInstanceState)
        Timber.d("onCreate: ${this::class.simpleName}")

        // Layer the saved custom accent theme overlay onto this Activity before any view or
        // dialog inflates and resolves color attributes. No-op for AUTO/LIGHT/DARK.
        ColorThemePrefs.applyThemeOverlay(this)

        _binding = getViewBinding()
        setContentView(binding.root)
        applyTvOverscanSafeAreaIfNeeded(binding.root)

        // Apply keep screen awake from the cached decision, then keep it in sync with settings.
        applyKeepScreenAwake()
        collectOnLifecycle(appSettings) { settings ->
            keepScreenAwakeDecision = keepScreenAwakeFor(settings)
            applyKeepScreenAwake()
            lastSecureFlagSettings = settings
            applySecureFlagIfEnabled(settings)
        }

        // Defer heavy initialization to allow first frame to render quickly
        val onCreateT0 = if (BuildConfig.DEBUG) SystemClock.uptimeMillis() else 0L
        binding.root.post {
            // The post can outlive the Activity when it is destroyed within the first frame.
            // onDestroy() has already nulled _binding by then, so bail out before setupViews() touches it.
            if (_binding == null || isDestroyed) return@post
            runDeferredSetup(onCreateT0)
        }
    }

    private fun runDeferredSetup(onCreateT0: Long) {
        if (BuildConfig.DEBUG) {
            val waitMs = SystemClock.uptimeMillis() - onCreateT0
            Timber.d(
                "BaseActivity.setupViews[${this::class.simpleName}]: START (waited ${waitMs}ms for first frame)"
            )
        }
        val setupT0 = if (BuildConfig.DEBUG) SystemClock.uptimeMillis() else 0L
        setupViews()
        if (BuildConfig.DEBUG) {
            val setupMs = SystemClock.uptimeMillis() - setupT0
            Timber.d("BaseActivity.setupViews[${this::class.simpleName}]: done in ${setupMs}ms")
        }
        observeData()
        viewsReady = true
        while (pendingViewsReadyActions.isNotEmpty()) {
            pendingViewsReadyActions.removeFirst().invoke()
        }
        if (resumePending) {
            resumePending = false
            onResumeWithViews()
        }
        // Set initial focus on any non-touch input device, and redirect off a scrollable
        // container to the first real control inside it so D-pad/keyboard focus never parks nowhere.
        if (shouldRequestInitialFocus()) {
            (getInitialFocusView() ?: _binding?.root)
                ?.let { FocusTargetResolver.resolveToLeafFocusable(it) ?: it }
                ?.requestFocus()
        }
    }

    /**
     * Re-inflate the layout for the current configuration and hand back the fresh binding.
     */
    protected fun rebindContentView(): VB {
        val rebuilt = getViewBinding()
        _binding = rebuilt
        setContentView(rebuilt.root)
        applyTvOverscanSafeAreaIfNeeded(rebuilt.root)
        return rebuilt
    }

    private fun applyTvOverscanSafeAreaIfNeeded(root: View) {
        if (!applyTvOverscanSafeArea || !isTvDevice()) return
        val overscan = tvOverscanInsets(isTv = true)
        root.updatePadding(
            left = root.paddingLeft + overscan.left,
            top = root.paddingTop + overscan.top,
            right = root.paddingRight + overscan.right,
            bottom = root.paddingBottom + overscan.bottom,
        )
    }

    override fun onStart() {
        super.onStart()
        AnimationPolicy.addLevelListener(powerPolicyListener)
    }

    override fun onResume() {
        super.onResume()
        lastSecureFlagSettings?.let { keepScreenAwakeDecision = keepScreenAwakeFor(it) }
        // Reapply wake lock in case it was cleared by the system while stopped.
        applyKeepScreenAwake()
        // Some OEMs clear window flags on background - re-apply from the last settings snapshot.
        lastSecureFlagSettings?.let { applySecureFlagIfEnabled(it) }
        if (viewsReady) {
            onResumeWithViews()
        } else {
            // setupViews() not run yet - defer until the post{} block finishes.
            resumePending = true
        }
    }

    override fun onPause() {
        super.onPause()
        // Drop a pending resume if the Activity was paused before setupViews() finished:
        // onResumeWithViews() must not fire after the first onPause.
        resumePending = false
    }

    override fun onStop() {
        AnimationPolicy.removeLevelListener(powerPolicyListener)
        super.onStop()
    }

    /**
     * Lifecycle hook for resume work that depends on lateinit fields initialised in setupViews().
     * Subclasses should override this instead of onResume() when they need access to those fields.
     * Guaranteed to fire only after setupViews()/observeData() have completed.
     */
    protected open fun onResumeWithViews() {}

    /**
     * Runs [action] now when setupViews()/observeData() have completed, otherwise right after they do.
     * Wrap an activity-result callback in it when the callback touches a lateinit built in setupViews():
     * a result pending across a recreation is dispatched at ON_START, before the deferred setup, and the
     * user's pick must be replayed rather than crash or be dropped. A destroyed Activity never runs it.
     */
    protected fun runWhenViewsReady(action: () -> Unit) {
        if (viewsReady) action() else pendingViewsReadyActions.addLast(action)
    }

    override fun onDestroy() {
        super.onDestroy()
        pendingViewsReadyActions.clear()
        _binding = null
        Timber.d("onDestroy: ${this::class.simpleName}")
    }

    /**
     * The keep-screen-on decision is settings-driven. The kit's screens are outdoor instruments; the
     * default is ON and a settings screen owns the flip.
     */
    protected open fun keepScreenAwakeFor(settings: AppSettings): Boolean =
        KeepScreenAwakePolicy.shouldKeepScreenAwake(settings.preventSleep)

    // Cached decision so onCreate/onResume can re-apply the flag synchronously between settings emissions.
    private var keepScreenAwakeDecision: Boolean = true

    protected val isKeepingScreenAwake: Boolean get() = keepScreenAwakeDecision

    // Subclasses exposing sensitive state override to true so the secure flag is applied when enabled.
    protected open fun isSensitiveScreen(): Boolean = false

    // Last settings snapshot so onResume and power-policy changes can re-apply flags synchronously.
    private var lastSecureFlagSettings: AppSettings? = null

    private val powerPolicyListener: () -> Unit = {
        _binding?.root?.post {
            if (_binding == null || isDestroyed) return@post
            val settings = lastSecureFlagSettings ?: return@post
            val updated = keepScreenAwakeFor(settings)
            if (updated != keepScreenAwakeDecision) {
                keepScreenAwakeDecision = updated
                applyKeepScreenAwake()
            }
        }
    }

    /**
     * Called when the device configuration changes (e.g., screen rotation).
     * Override this method in subclasses to handle layout recalculations
     * when the screen orientation changes.
     */
    protected open fun onLayoutConfigurationChanged(newConfig: Configuration) {
        // Default: do nothing. Subclasses can override to recalculate layouts.
    }

    override fun onConfigurationChanged(newConfig: Configuration) {
        super.onConfigurationChanged(newConfig)
        val orientation = if (newConfig.orientation == Configuration.ORIENTATION_LANDSCAPE) {
            "LANDSCAPE"
        } else {
            "PORTRAIT"
        }
        Timber.d(
            "onConfigurationChanged: ${this::class.simpleName}, " +
                "orientation=$orientation, screenWidthDp=${newConfig.screenWidthDp}"
        )

        _binding?.root?.post {
            if (_binding == null || isDestroyed) return@post
            onLayoutConfigurationChanged(newConfig)
        }
    }

    override fun dispatchTouchEvent(ev: MotionEvent?): Boolean {
        // Never route finger taps through the mouse helper (emulator/Quest3/touchpad TVs can
        // mark touch events with SOURCE_MOUSE in event.source).
        val isFinger = ev?.getToolType(0) == MotionEvent.TOOL_TYPE_FINGER
        if (!isFinger && _binding != null && activityMouseDispatchHelper.handleTouchEvent(ev)) {
            return true
        }
        return super.dispatchTouchEvent(ev)
    }

    override fun dispatchGenericMotionEvent(event: MotionEvent): Boolean {
        // Gamepad/joystick stick navigation runs before mouse routing. Left stick moves focus
        // (D-pad equivalent), right stick scrolls the active container.
        if (_binding != null && shouldHandleGamepadNavigation() && handleGamepadNavigation(event)) {
            return true
        }
        val isFinger = event.getToolType(0) == MotionEvent.TOOL_TYPE_FINGER
        // Let the hovered view consume wheel events natively first; fall back to the Activity
        // helper only when nothing under the pointer handles ACTION_SCROLL.
        if (!isFinger && _binding != null && event.actionMasked == MotionEvent.ACTION_SCROLL) {
            val nativeConsumed = super.dispatchGenericMotionEvent(event)
            if (nativeConsumed) return true
            return activityMouseDispatchHelper.handleGenericMotionEvent(event)
        }
        if (!isFinger && _binding != null && activityMouseDispatchHelper.handleGenericMotionEvent(event)) {
            return true
        }
        return super.dispatchGenericMotionEvent(event)
    }

    /**
     * Apply one analog-stick sample as focus movement or container scroll. Returns true only when
     * focus actually moved/redirected or a scroll target consumed the scroll - otherwise the event
     * falls through to mouse routing and super.
     */
    private fun handleGamepadNavigation(event: MotionEvent): Boolean {
        return when (val intent = gamepadNavigationTranslator.translate(event)) {
            is GamepadNavIntent.FocusMove -> moveFocusForGamepad(intent.direction)
            is GamepadNavIntent.Scroll -> {
                val container = getGamepadScrollTargetView() ?: return false
                val target = findBoundedScrollTarget(container, intent.dx, intent.dy)
                target?.scrollBy(intent.dx, intent.dy)
                target != null
            }
            null -> false
        }
    }

    private fun moveFocusForGamepad(direction: Int): Boolean {
        val root = _binding?.root as? ViewGroup ?: return false
        val current = currentFocus
        // If focus is parked on a scrollable container, enter the first real control first.
        if (FocusTargetResolver.isFocusTrapContainer(current)) {
            val source = current ?: getInitialFocusView() ?: root
            val leaf = FocusTargetResolver.resolveToLeafFocusable(source)
            if (leaf != null && leaf !== current && leaf.requestFocus()) return true
        }
        val next = FocusFinder.getInstance().findNextFocus(root, current, direction)
        return next != null && next !== current && next.requestFocus()
    }

    private fun applyKeepScreenAwake() {
        if (keepScreenAwakeDecision) {
            window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        } else {
            window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        }
    }

    // Block screenshots / Recents preview on sensitive screens when the setting is ON.
    private fun applySecureFlagIfEnabled(settings: AppSettings) {
        val secure = isSensitiveScreen() && settings.secureSensitiveScreens
        if (secure) {
            window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        } else {
            window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
        }
    }

    /**
     * Re-run the secure-flag decision now.
     */
    protected fun refreshSecureFlag() {
        lastSecureFlagSettings?.let { applySecureFlagIfEnabled(it) }
    }

    // -- TV / keyboard navigation --

    /**
     * Centralised key dispatch for TV remotes, physical keyboards, and gamepad shoulder buttons.
     *
     * Routing order:
     * 1. Guard focus if parked on a scrollable container when a directional key arrives.
     * 2. Route through [TvKeyRouter]; if it produces a [TvNavAction], offer to [onTvNavigation].
     * 3. Handle unconsumed gamepad L1/R1 page-jumps.
     * 4. Fall through to [super.dispatchKeyEvent] (Android focus traversal).
     */
    override fun dispatchKeyEvent(event: KeyEvent): Boolean {
        if (guardContainerFocusOnDirectionalKey(event)) return true
        val action = tvKeyRouter.route(event)
        if (action != null) {
            if (onTvNavigation(action)) return true
        }
        if (handleGamepadShoulderPageJump(event)) return true
        return super.dispatchKeyEvent(event)
    }

    private fun handleGamepadShoulderPageJump(event: KeyEvent): Boolean {
        if (event.action != KeyEvent.ACTION_DOWN) return false
        if (!shouldHandleGamepadNavigation()) return false
        val fromGamepad = (event.source and InputDevice.SOURCE_GAMEPAD) == InputDevice.SOURCE_GAMEPAD ||
            (event.source and InputDevice.SOURCE_JOYSTICK) == InputDevice.SOURCE_JOYSTICK
        if (!fromGamepad) return false
        val forward = when (event.keyCode) {
            KeyEvent.KEYCODE_BUTTON_R1 -> true
            KeyEvent.KEYCODE_BUTTON_L1 -> false
            else -> return false
        }
        return onGamepadPageJump(forward)
    }

    /**
     * Page-jump on an unconsumed gamepad shoulder button. Default page-scrolls
     * [getGamepadScrollTargetView] by roughly one viewport; pager/tab screens override for true
     * page/tab change. Returns false (nothing can scroll that way) so the key falls through
     * unchanged. S0508.
     */
    protected open fun onGamepadPageJump(forward: Boolean): Boolean {
        val container = getGamepadScrollTargetView() ?: return false
        val delta = if (forward) container.height else -container.height
        val target = findBoundedScrollTarget(container, 0, delta)
        target?.scrollBy(0, delta)
        return target != null
    }

    /**
     * Runtime counterpart to the initial-focus redirect: if the first directional key on a
     * non-touch device lands while focus is parked on a scrollable container (or nowhere),
     * pull focus onto the first real control inside it and consume that key.
     */
    private fun guardContainerFocusOnDirectionalKey(event: KeyEvent): Boolean {
        if (event.action != KeyEvent.ACTION_DOWN) return false
        if (!isDirectionalKey(event.keyCode)) return false
        if (!shouldGuardContainerFocus()) return false
        if (!isNonTouchInputActive()) return false
        val focused = currentFocus
        if (!FocusTargetResolver.isFocusTrapContainer(focused)) return false
        val source = focused ?: getInitialFocusView() ?: _binding?.root ?: return false
        val leaf = FocusTargetResolver.resolveToLeafFocusable(source) ?: return false
        return leaf !== focused && leaf.requestFocus()
    }

    private fun isDirectionalKey(keyCode: Int): Boolean = when (keyCode) {
        KeyEvent.KEYCODE_DPAD_UP,
        KeyEvent.KEYCODE_DPAD_DOWN,
        KeyEvent.KEYCODE_DPAD_LEFT,
        KeyEvent.KEYCODE_DPAD_RIGHT -> true
        else -> false
    }

    /**
     * Hook for subclasses to react to TV remote / keyboard semantic actions.
     *
     * @return true if the action was fully consumed and should not be propagated further.
     */
    protected open fun onTvNavigation(action: TvNavAction): Boolean = false

    /**
     * The view that should receive initial focus when the Activity opens on a non-touch device.
     * Default null: focus lands on the content root and [FocusTargetResolver] resolves the first leaf.
     */
    protected open fun getInitialFocusView(): View? = null

    /**
     * Optional explicit target for mouse-wheel scrolling on simple screens.
     */
    protected open fun getMouseScrollTargetView(): View? = null

    /**
     * Opt-out for the shared gamepad/joystick navigation layer.
     */
    protected open fun shouldHandleGamepadNavigation(): Boolean = true

    /**
     * Target container for right-stick scrolling. Defaults to the mouse-wheel scroll target.
     */
    protected open fun getGamepadScrollTargetView(): View? = getMouseScrollTargetView()

    /**
     * Keyboard/D-pad focus can land on a non-clickable child inside a clickable row or card.
     * Walk up the parent chain so Enter/Center activates the owning control instead of no-oping.
     */
    protected fun activateFocusedViewOrAncestor(startView: View? = currentFocus): Boolean {
        var candidate = startView
        while (candidate != null) {
            if (candidate.performClick()) return true
            candidate = candidate.parent as? View
        }
        return false
    }

    /**
     * Default context-click behaviour: long-click the current interaction target.
     */
    protected open fun onMouseContextClick(view: View, x: Float, y: Float) {
        if (!view.performLongClick()) {
            _binding?.root?.performLongClick()
        }
    }

    /**
     * Middle-click is a no-op by default; richer surfaces override it explicitly.
     */
    protected open fun onMouseMiddleClick(view: View) = Unit

    /**
     * Back-button mouse input maps to the Activity back stack by default.
     */
    protected open fun onMouseNavigateBack(view: View) {
        onBackPressedDispatcher.onBackPressed()
    }

    /**
     * Forward-button mouse input is screen-specific, so the base contract stays no-op.
     */
    protected open fun onMouseNavigateForward(view: View) = Unit

    /**
     * True when the app runs on a TV device (Android TV / Google TV / Fire TV): FEATURE_LEANBACK
     * resists fake-TV boxes, the TV UI mode catches stripped-down systems that omit Leanback.
     */
    protected fun isTvDevice(): Boolean {
        val isTvUiMode = (resources.configuration.uiMode and Configuration.UI_MODE_TYPE_MASK) ==
            Configuration.UI_MODE_TYPE_TELEVISION
        return hasLeanback || isTvUiMode
    }

    // Reached on every directional key-down; below API 30 hasSystemFeature is an uncached binder
    // call. The feature set is fixed for the device, unlike uiMode which a dock can change.
    private val hasLeanback: Boolean by lazy(LazyThreadSafetyMode.NONE) {
        packageManager.hasSystemFeature(PackageManager.FEATURE_LEANBACK)
    }

    /**
     * True when the Activity should auto-request initial focus on the view returned by
     * [getInitialFocusView]. Subclasses can override to opt out on screens where forced initial
     * focus would be disruptive.
     */
    protected open fun shouldRequestInitialFocus(): Boolean = isNonTouchInputActive()

    /**
     * True when the user is driving the UI with a non-touch input device (TV remote / D-pad,
     * gamepad, attached mouse, or hardware keyboard).
     */
    protected fun isNonTouchInputActive(): Boolean {
        if (isTvDevice()) return true
        val notTouchMode = window?.decorView?.isInTouchMode == false
        val hasHardwareKeyboard = resources.configuration.keyboard != Configuration.KEYBOARD_NOKEYS
        return notTouchMode || hasHardwareKeyboard
    }

    /**
     * Opt-out for the dispatch-time focus-container guard. Default true: a directional key that
     * lands on a scrollable container first redirects focus to the first real control inside it.
     */
    protected open fun shouldGuardContainerFocus(): Boolean = true
}

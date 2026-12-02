package com.sza.tourist.wear.ui.apps.waterflashlight

import android.view.KeyEvent

/**
 * Decides whether an input on the water flashlight is the owner leaving or water pressing.
 *
 * S2516 let any key release end the light, because no per-model keycode had been measured and being
 * unable to leave was judged the worse failure. Water takes that rule: the system back gesture on a
 * wet glass reaches the app as a single back, and a button squeezed by a swimming stroke as a single
 * short press, so one event cannot be told from the owner's. Two shapes can be:
 *
 * - a key HELD past [EXIT_HOLD_MS], for a watch whose button reaches the app at all;
 * - a STREAK of [STREAK_PRESSES_TO_LEAVE] single events inside [STREAK_WINDOW_MS] - backs, or key
 *   releases whose press never arrived.
 *
 * The streak is the exit that exists everywhere. Measured on the Galaxy Watch 7 (2026-09-23), neither
 * physical button reaches the app - the top one is power, the system takes both halves of the bottom
 * one (Recents on a press, the wallet on a hold) - and the back gesture is the only input left, and it
 * carries no duration to hold.
 *
 * The keycode carries no meaning of its own, so no watch model is assumed. The clock is the caller's:
 * every entry point takes the current time, so the rules are testable without a device.
 */
class WaterFlashlightExitGate {

    private var pressedKeyCode: Long? = null
    private var pressedAtMs = 0L
    private var streakPresses = 0
    private var streakStartMs = 0L

    /**
     * A key going down. While a key is held the platform repeats this event, so only the first one
     * starts the clock - re-stamping on every repeat would make a held key look freshly pressed and no
     * hold could ever reach the threshold.
     *
     * S4876: only the caller's elapsed time ([EXIT_HOLD_MS]) decides a hold. Android's `FLAG_LONG_PRESS`
     * fires at ~500 ms and `repeatCount > 0` on the very first key repeat, so honouring either ended the
     * lock a full second before the contract's 1500 ms hold.
     */
    fun onKeyDown(keyCode: Long, nowMs: Long) {
        if (pressedKeyCode != keyCode) {
            pressedKeyCode = keyCode
            pressedAtMs = nowMs
        }
    }

    /** True when this release is a deliberate exit. */
    fun onKeyUp(keyCode: Long, nowMs: Long): Boolean {
        val pressedAt = pressedAtMs.takeIf { pressedKeyCode == keyCode }
        pressedKeyCode = null
        if (pressedAt != null) {
            streakPresses = 0
            return nowMs - pressedAt >= EXIT_HOLD_MS
        }
        return countStreakPress(nowMs)
    }

    /**
     * A back as the navigation dispatcher delivers it - one event per gesture or per press, with no
     * down half to time - so it can only count towards the streak. True when it completes one.
     */
    fun onBack(nowMs: Long): Boolean = countStreakPress(nowMs)

    private fun countStreakPress(nowMs: Long): Boolean {
        if (streakPresses == 0 || nowMs - streakStartMs > STREAK_WINDOW_MS) {
            streakStartMs = nowMs
            streakPresses = 0
        }
        streakPresses++
        val complete = streakPresses >= STREAK_PRESSES_TO_LEAVE
        // A completed streak is spent: a fourth back arriving before the screen is gone must start a
        // new one, or it would leave a second time and take the screen underneath with it.
        if (complete) {
            streakPresses = 0
        }
        return complete
    }

    companion object {
        const val EXIT_HOLD_MS = 1500L
        const val STREAK_WINDOW_MS = 2000L
        const val STREAK_PRESSES_TO_LEAVE = 3

        /**
         * S4876: true only when a `KEYCODE_BACK` event carries positive hardware origin - a non-virtual
         * input device (`device.isVirtual == false`) and no `FLAG_VIRTUAL_HARD_KEY`.
         *
         * Touch-driven Back swipes and navigation-bar Back taps either go straight to `OnBackPressedDispatcher`
         * without a key event, or arrive from the virtual keyboard device (`deviceId == -1`, `isVirtual == true`)
         * or with `FLAG_VIRTUAL_HARD_KEY`. None of those may count towards a touch-lock exit streak, because
         * water on the glass produces them.
         */
        fun isIdentifiedHardwareKey(deviceIsVirtual: Boolean?, flags: Int): Boolean {
            if (deviceIsVirtual != false) return false
            return (flags and KeyEvent.FLAG_VIRTUAL_HARD_KEY) == 0
        }

        /**
         * S4930: true when the activity is stopping because a system-owned hardware button (Home, Recents,
         * or an app shortcut button that the OS intercepts before any key event reaches the app) moved the
         * task out of the foreground while the display stays interactive.
         *
         * On Wear OS watches such as Galaxy Watch 7, neither physical button delivers a `KeyEvent` to the
         * app: the top button is Home/Power and the bottom button is Recents/Wallet. When the touch lock
         * consumes every pointer event on the glass, no touch gesture can pause or stop the activity, so an
         * `ON_STOP` while the screen is still interactive and not changing configuration can only come from a
         * physical system button press. Treating that stop as the owner's exit closes the water flashlight
         * or lifts the Tourist lock instead of leaving the screen touch-locked when the owner returns.
         */
        fun isSystemButtonLeave(isInteractive: Boolean, isChangingConfigurations: Boolean): Boolean =
            isInteractive && !isChangingConfigurations
    }
}

package com.sza.tourist.core.ui

import com.sza.tourist.core.util.AnimationPolicy
import com.sza.tourist.core.util.PowerPolicyLevel

/**
 * S3285: the single answer to "must this window keep the screen on".
 *
 * Pure and free of Android types, so it is unit-testable.
 */
object KeepScreenAwakePolicy {

    /**
     * S2536: the global hold stands down in the power-saving level, whatever the user setting says.
     * The level is passed in rather than read here so a caller that already has it (or a test) does
     * not depend on process-wide state.
     */
    fun shouldKeepScreenAwake(
        preventSleep: Boolean,
        level: PowerPolicyLevel = AnimationPolicy.level,
    ): Boolean = preventSleep && level != PowerPolicyLevel.SAVING
}

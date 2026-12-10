package com.sza.tourist.utils

import android.app.Activity
import android.content.Context
import android.content.pm.PackageManager
import android.content.res.Configuration
import android.content.res.Resources
import android.graphics.Color
import android.graphics.Rect
import android.text.TextPaint
import android.util.TypedValue
import android.view.View
import android.widget.TextView
import androidx.annotation.DimenRes
import androidx.core.graphics.Insets
import androidx.core.view.ViewCompat
import androidx.core.view.WindowCompat
import androidx.core.view.WindowInsetsCompat
import androidx.core.view.doOnPreDraw
import androidx.core.view.updatePadding
import com.google.android.material.color.MaterialColors
import com.sza.tourist.R
import java.text.BreakIterator
import kotlin.math.ceil

/**
 * Returns the status bar height in pixels.
 *
 * Three-tier fallback for OEM Android 8.x (API 26/27) devices where
 * WindowInsetsCompat.Type.statusBars() may report 0 despite a visible status bar:
 * 1. Modern typed API (correct on API 30+ and well-behaved OEMs).
 * 2. Deprecated systemWindowInsetTop (broader OEM compatibility on API 20-29).
 * 3. System resource "status_bar_height" (always available, OEM-independent).
 */
@Suppress("DEPRECATION")
fun WindowInsetsCompat.getStatusBarHeightSafe(resources: Resources): Int {
    val fromType = getInsets(WindowInsetsCompat.Type.statusBars()).top
    if (fromType > 0) return fromType
    val fromSystemWindow = systemWindowInsetTop
    if (fromSystemWindow > 0) return fromSystemWindow
    val resourceId = resources.getIdentifier("status_bar_height", "dimen", "android")
    return if (resourceId > 0) resources.getDimensionPixelSize(resourceId) else 0
}

/**
 * Keep important content and action targets inside system-bar safe bounds.
 *
 * Ordinary screens must apply these insets even when they do not explicitly opt into fullscreen UI.
 * Insets are passed through (not consumed) so sibling views in the same window still receive them.
 * [onApplied] reports the per-edge inset deltas that were added on top of the captured base padding
 * (0 for any disabled edge); callers use it for diagnostics.
 *
 * [useStatusBarHeightFallback] protects screens that would otherwise slide under a bar the window has
 * not measured yet; for a surface that hides the bar on purpose, pass false - the fallback would
 * reserve a band for something that is no longer there.
 *
 * The base padding is captured on the FIRST call for a given view and reused by every later one, so
 * re-applying with a different edge mask recomputes from the bare view instead of stacking one inset
 * on top of the one it added last time. Re-applying only to pick up a changed inset still needs no
 * call at all: the registered listener does it, and `ViewCompat.requestApplyInsets` asks for a fresh
 * dispatch.
 */
fun View.applySystemBarInsetPadding(
    applyLeft: Boolean = true,
    applyTop: Boolean = true,
    applyRight: Boolean = true,
    applyBottom: Boolean = true,
    useStatusBarHeightFallback: Boolean = true,
    onApplied: ((left: Int, top: Int, right: Int, bottom: Int) -> Unit)? = null,
) {
    val base = systemBarInsetBasePadding()
    val baseLeft = base.left
    val baseTop = base.top
    val baseRight = base.right
    val baseBottom = base.bottom

    fun apply(insets: WindowInsetsCompat) {
        val systemBars = insets.getInsets(WindowInsetsCompat.Type.systemBars())
        val cutout = insets.getInsets(WindowInsetsCompat.Type.displayCutout())
        val left = if (applyLeft) maxOf(systemBars.left, cutout.left) else 0
        val top = if (applyTop) {
            val statusBarTop = if (useStatusBarHeightFallback) {
                insets.getStatusBarHeightSafe(resources)
            } else {
                systemBars.top
            }
            maxOf(systemBars.top, cutout.top, statusBarTop)
        } else {
            0
        }
        val right = if (applyRight) maxOf(systemBars.right, cutout.right) else 0
        val bottom = if (applyBottom) maxOf(systemBars.bottom, cutout.bottom) else 0
        updatePadding(
            left = baseLeft + left,
            top = baseTop + top,
            right = baseRight + right,
            bottom = baseBottom + bottom,
        )
        onApplied?.invoke(left, top, right, bottom)
    }

    ViewCompat.setOnApplyWindowInsetsListener(this) { _, insets ->
        apply(insets)
        insets
    }
    ViewCompat.getRootWindowInsets(this)?.let(::apply) ?: ViewCompat.requestApplyInsets(this)
}

/**
 * Sets the status and navigation bar icon shade for a screen that does NOT draw behind the bars (S4703).
 *
 * Without edge-to-edge the bars' transparent theme color shows the window background through them, and
 * the platform default icon shade is light - invisible on the white day-theme background. The shade
 * follows `android:colorBackground`: the themes set it to the same value as the window background, which
 * itself may be a drawable with no single luminance. Edge-to-edge screens must not call this: their bars
 * sit over app content and `enableEdgeToEdge()` already picks the shade.
 */
fun Activity.matchSystemBarIconsToBackground() {
    val background = MaterialColors.getColor(this, android.R.attr.colorBackground, Color.WHITE)
    val darkIcons = MaterialColors.isColorLight(background)
    WindowCompat.getInsetsController(window, window.decorView).apply {
        isAppearanceLightStatusBars = darkIcons
        isAppearanceLightNavigationBars = darkIcons
    }
}

/**
 * Shrinks the text until its widest unbreakable run fits on one line, never below [minTextSizePx].
 */
fun TextView.keepLongestWordOnOneLine(minTextSizePx: Float) {
    val fitter = LongestWordFitter(minTextSizePx)
    removeOnLayoutChangeListener(fitter)
    addOnLayoutChangeListener(fitter)
}

private data class LongestWordFitter(val minTextSizePx: Float) : View.OnLayoutChangeListener {
    override fun onLayoutChange(
        view: View,
        left: Int,
        top: Int,
        right: Int,
        bottom: Int,
        oldLeft: Int,
        oldTop: Int,
        oldRight: Int,
        oldBottom: Int,
    ) {
        view.doOnPreDraw { (view as? TextView)?.shrinkLongestWordToWidth(minTextSizePx) }
    }
}

private fun TextView.shrinkLongestWordToWidth(minTextSizePx: Float) {
    val available = width - totalPaddingLeft - totalPaddingRight
    if (available <= 0 || textSize <= minTextSizePx) return
    val probe = TextPaint(paint)
    var size = textSize
    while (size > minTextSizePx && probe.widestUnbreakableRun(text) > available) {
        size = (size - 1f).coerceAtLeast(minTextSizePx)
        probe.textSize = size
    }
    if (size < textSize) setTextSize(TypedValue.COMPLEX_UNIT_PX, size)
}

private fun TextPaint.widestUnbreakableRun(text: CharSequence): Float {
    val source = text.toString()
    val breaker = BreakIterator.getLineInstance().apply { setText(source) }
    var widest = 0f
    var start = breaker.first()
    var end = breaker.next()
    while (end != BreakIterator.DONE) {
        widest = maxOf(widest, measureText(source.substring(start, end).trimEnd()))
        start = end
        end = breaker.next()
    }
    return widest
}

/**
 * The narrowest width the text can wrap into without a word being split, padding included (S4788).
 *
 * Read off the paint and the current text, never by measuring the view, so a width cap a layout already
 * put on the view does not feed back into a decision that is derived from this value.
 */
fun TextView.widestUnbreakableRunPx(): Int =
    ceil(paint.widestUnbreakableRun(text)).toInt() + compoundPaddingLeft + compoundPaddingRight

/**
 * A size floor that must not grow with the system font scale (S4788).
 *
 * `getDimension` of an `sp` dimen is multiplied by the font scale, so at 2.0 a "tiny" floor is twice as
 * large and a fixed-width control would stop shrinking above the width its word needs. An `sp` value is
 * read as the same number of `dp`; any other unit has no font scale to ignore and is returned as it is.
 */
fun Resources.dimenIgnoringFontScale(@DimenRes id: Int): Float {
    val value = TypedValue()
    getValue(id, value, true)
    if (value.type != TypedValue.TYPE_DIMENSION || value.complexUnit != TypedValue.COMPLEX_UNIT_SP) {
        return getDimension(id)
    }
    val number = TypedValue.complexToFloat(value.data)
    return TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_DIP, number, displayMetrics)
}

/**
 * The view's padding as it stood before any inset was added to it, remembered on the view itself.
 *
 * Read on every [applySystemBarInsetPadding] call and written only by the first one: the padding the
 * later calls see is the previous call's own output, and measuring from that is what turns a repeated
 * application into a compounding one.
 */
private fun View.systemBarInsetBasePadding(): Rect {
    val remembered = getTag(R.id.systemBarInsetBasePadding) as? Rect
    if (remembered != null) {
        return remembered
    }
    return Rect(paddingLeft, paddingTop, paddingRight, paddingBottom)
        .also { setTag(R.id.systemBarInsetBasePadding, it) }
}

/**
 * True when running on an Android TV / Google TV / Fire TV device (Leanback feature or TV UI mode).
 * Mirrors [com.sza.tourist.core.ui.BaseActivity.isTvDevice] for views outside a BaseActivity.
 */
fun Context.isTvOverscanDevice(): Boolean {
    val isTvUiMode = (resources.configuration.uiMode and Configuration.UI_MODE_TYPE_MASK) ==
        Configuration.UI_MODE_TYPE_TELEVISION
    return isTvUiMode || packageManager.hasSystemFeature(PackageManager.FEATURE_LEANBACK)
}

/**
 * 5% TV overscan safe-area insets (48dp horizontal, 27dp vertical on 960x540dp TV viewports).
 * Returns [Insets.NONE] on non-TV devices so phones, tablets and VR layouts stay untouched.
 */
fun Context.tvOverscanInsets(isTv: Boolean = isTvOverscanDevice()): Insets {
    if (!isTv) return Insets.NONE
    return resolveTvOverscanInsets(
        isTv = true,
        horizontalPx = resources.getDimensionPixelSize(R.dimen.tv_overscan_horizontal),
        verticalPx = resources.getDimensionPixelSize(R.dimen.tv_overscan_vertical),
    )
}

internal fun resolveTvOverscanInsets(isTv: Boolean, horizontalPx: Int, verticalPx: Int): Insets {
    if (!isTv) return Insets.NONE
    val horizontal = horizontalPx.coerceAtLeast(0)
    val vertical = verticalPx.coerceAtLeast(0)
    return Insets.of(horizontal, vertical, horizontal, vertical)
}

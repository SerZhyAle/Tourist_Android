package com.sza.tourist.ui.stopwatch.helpers

import android.content.Context
import android.text.TextPaint
import android.util.AttributeSet
import android.util.TypedValue
import android.widget.TextView
import androidx.constraintlayout.widget.ConstraintLayout
import com.sza.tourist.R
import kotlin.math.ceil

/**
 * The button row of one stopwatch region. It gives both buttons the largest target the region has room for
 * before its flow places them; the rule itself is [StopwatchRegionButtonSizer]'s.
 *
 * The size is settled inside the measure pass because only there is the region's height known: the row is
 * the last child of a weighted column, so its height limit is the whole region. Doing it after layout would
 * draw one frame with small buttons every time the participant count changes.
 */
class StopwatchRegionButtonPanel @JvmOverloads constructor(
    context: Context,
    attrs: AttributeSet? = null,
) : ConstraintLayout(context, attrs) {

    private class Command(val button: TextView, val labels: List<String>)

    private val tokens = StopwatchRegionButtonSizer.Tokens(
        minWidth = resources.getDimensionPixelSize(R.dimen.stopwatch_region_button_min_width),
        largeWidth = resources.getDimensionPixelSize(R.dimen.stopwatch_region_button_large_width),
        minHeight = resources.getDimensionPixelSize(R.dimen.stopwatch_region_button_min_height),
        largeHeight = resources.getDimensionPixelSize(R.dimen.stopwatch_region_button_large_height),
        gap = resources.getDimensionPixelSize(R.dimen.token_spacing_8),
    )
    private val baseTextSize = resources.getDimension(R.dimen.stopwatch_region_button_text_size)
    private val largeTextSize = resources.getDimension(R.dimen.stopwatch_region_button_large_text_size)

    private var primary: Command? = null
    private var secondary: Command? = null
    private var sizedWidth = UNSIZED
    private var sizedHeight = UNSIZED

    /**
     * Names the captions each button switches between, so that its width is reserved for the widest one and
     * neither button moves under the finger when Start turns into Lap.
     */
    fun reserveStates(
        primaryButton: TextView,
        primaryLabels: List<String>,
        secondaryButton: TextView,
        secondaryLabels: List<String>,
    ) {
        primary = Command(primaryButton, primaryLabels)
        secondary = Command(secondaryButton, secondaryLabels)
        sizedWidth = UNSIZED
        sizedHeight = UNSIZED
        requestLayout()
    }

    override fun onMeasure(widthMeasureSpec: Int, heightMeasureSpec: Int) {
        val bounded = MeasureSpec.getMode(widthMeasureSpec) != MeasureSpec.UNSPECIFIED &&
            MeasureSpec.getMode(heightMeasureSpec) != MeasureSpec.UNSPECIFIED
        if (bounded) {
            sizeButtons(
                panelWidth = MeasureSpec.getSize(widthMeasureSpec) - paddingLeft - paddingRight,
                regionHeight = MeasureSpec.getSize(heightMeasureSpec),
            )
        }
        super.onMeasure(widthMeasureSpec, heightMeasureSpec)
    }

    private fun sizeButtons(panelWidth: Int, regionHeight: Int) {
        val first = primary ?: return
        val second = secondary ?: return
        // The running time repaints this screen many times a second; the size changes only with the room.
        if (panelWidth == sizedWidth && regionHeight == sizedHeight) return
        sizedWidth = panelWidth
        sizedHeight = regionHeight
        val sizes = StopwatchRegionButtonSizer.resolve(
            panelWidth = panelWidth,
            regionHeight = regionHeight,
            tokens = tokens,
            large = contentWidths(first, second, largeTextSize),
            base = contentWidths(first, second, baseTextSize),
        )
        val textSize = if (sizes.largeText) largeTextSize else baseTextSize
        applySize(first.button, sizes.primaryWidth, sizes.height, textSize)
        applySize(second.button, sizes.secondaryWidth, sizes.height, textSize)
    }

    private fun contentWidths(first: Command, second: Command, textSize: Float) =
        StopwatchRegionButtonSizer.ContentWidths(
            primary = contentWidth(first, textSize),
            secondary = contentWidth(second, textSize),
        )

    private fun contentWidth(command: Command, textSize: Float): Int {
        val paint = TextPaint(command.button.paint).apply { this.textSize = textSize }
        val widest = command.labels.maxOfOrNull { paint.measureText(it) } ?: 0f
        return ceil(widest).toInt() + command.button.compoundPaddingLeft + command.button.compoundPaddingRight
    }

    private fun applySize(button: TextView, width: Int, height: Int, textSize: Float) {
        if (button.textSize != textSize) button.setTextSize(TypedValue.COMPLEX_UNIT_PX, textSize)
        if (button.minWidth != width) button.minWidth = width
        if (button.minHeight != height) button.minHeight = height
    }

    private companion object {
        const val UNSIZED = -1
    }
}

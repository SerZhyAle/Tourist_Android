package com.sza.tourist.ui.stopwatch.helpers

/**
 * How large the two buttons of a stopwatch region are, in pixels.
 *
 * Start/Lap and Stop/Reset are pressed on the run and without looking, so they take the largest target
 * the region has room for (owner, 2026-12-12, TOURST-0175). The target is a minimum size, never a stretch:
 * it stops at the large tokens, and a longer caption still makes its own button wider.
 *
 * The region decides, not the screen: the same phone gives one participant the whole display and four a
 * quarter of it each, and a size fixed per screen either wastes the first or leaves no room for the time
 * in the second.
 */
internal object StopwatchRegionButtonSizer {

    /** Share of the region's height the buttons may take when both stand in one row. */
    private const val ONE_ROW_SHARE = 0.35f

    /** The same for two rows, which happens only when the captions cannot share one. */
    private const val TWO_ROW_SHARE = 0.45f

    data class Tokens(
        val minWidth: Int,
        val largeWidth: Int,
        val minHeight: Int,
        val largeHeight: Int,
        val gap: Int,
    )

    /** Width each button needs for the widest caption it ever shows, padding included. */
    data class ContentWidths(val primary: Int, val secondary: Int)

    data class Sizes(
        val primaryWidth: Int,
        val secondaryWidth: Int,
        val height: Int,
        val largeText: Boolean,
    )

    /**
     * @param panelWidth width the two buttons share
     * @param regionHeight height of the whole region: the time, the laps and the buttons together
     * @param large caption widths at the large type size, used only when both buttons still share a row
     * @param base caption widths at the ordinary type size
     */
    fun resolve(
        panelWidth: Int,
        regionHeight: Int,
        tokens: Tokens,
        large: ContentWidths,
        base: ContentWidths,
    ): Sizes {
        val largeText = fitsOneRow(panelWidth, tokens, large)
        val content = if (largeText) large else base
        val primaryNeed = maxOf(content.primary, tokens.minWidth)
        val secondaryNeed = maxOf(content.secondary, tokens.minWidth)
        return if (largeText || fitsOneRow(panelWidth, tokens, base)) {
            // A long neighbour takes its room first: growing this button must not push that one to a second row.
            val target = minOf(tokens.largeWidth, (panelWidth - tokens.gap) / 2)
            val primary = maxOf(primaryNeed, minOf(target, panelWidth - tokens.gap - secondaryNeed))
            val secondary = maxOf(secondaryNeed, minOf(target, panelWidth - tokens.gap - primary))
            Sizes(primary, secondary, rowHeight(regionHeight * ONE_ROW_SHARE, tokens), largeText)
        } else {
            val target = minOf(tokens.largeWidth, panelWidth)
            val rowShare = (regionHeight * TWO_ROW_SHARE - tokens.gap) / 2
            Sizes(
                primaryWidth = maxOf(primaryNeed, target),
                secondaryWidth = maxOf(secondaryNeed, target),
                height = rowHeight(rowShare, tokens),
                largeText = false,
            )
        }
    }

    private fun fitsOneRow(panelWidth: Int, tokens: Tokens, content: ContentWidths): Boolean =
        maxOf(content.primary, tokens.minWidth) + tokens.gap +
            maxOf(content.secondary, tokens.minWidth) <= panelWidth

    private fun rowHeight(share: Float, tokens: Tokens): Int =
        share.toInt().coerceIn(tokens.minHeight, tokens.largeHeight)
}

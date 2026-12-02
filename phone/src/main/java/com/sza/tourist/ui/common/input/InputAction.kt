package com.sza.tourist.ui.common.input

/**
 * Direction for focus movement produced by arrow keys and D-pad.
 */
enum class FocusDirection {
    UP, DOWN, LEFT, RIGHT, FIRST, LAST, NEXT, PREVIOUS
}

/**
 * Semantic input action emitted by the shared keyboard/mouse parsers.
 *
 * Scoped to the dialog and mouse actions consumed by `DialogKeyboardDelegate` and
 * `MouseEventHandler`.
 */
sealed interface InputAction {

    /** Move focus in [direction]. */
    data class MoveFocus(val direction: FocusDirection) : InputAction

    /** Toggle selection of current item (Space / Insert). */
    data object ToggleSelection : InputAction

    data object ShowHelp : InputAction          // F1
    data object ToggleFavourite : InputAction   // middle-click

    // -------- dialog primary / secondary --------
    data object DialogPrimary : InputAction      // Enter / Numpad Enter
    data object DialogDismiss : InputAction      // Escape

    // -------- mouse semantics --------
    /** Raw wheel action; surface decides scroll / zoom / seek. */
    data class ScrollWheel(
        val deltaY: Float,
        val deltaX: Float = 0f,
        val withShift: Boolean = false,
        val withCtrl: Boolean = false,
    ) : InputAction

    /** Right-click with cursor coordinates for anchored menus. */
    data class ShowContextMenuAt(val x: Float, val y: Float) : InputAction

    /** Double-click. Surface decides what "open" means. */
    data object DoubleClickOpen : InputAction

    /** Navigation back (XButton1). */
    data object MouseNavigateBack : InputAction

    /** Navigation forward (XButton2). */
    data object MouseNavigateForward : InputAction
}

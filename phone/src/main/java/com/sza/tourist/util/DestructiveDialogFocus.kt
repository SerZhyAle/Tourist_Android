package com.sza.tourist.util

import android.os.Build
import android.view.View
import androidx.appcompat.app.AlertDialog

/**
 * Non-destructive confirmation dialogs (such as permission explanations) open with default focus on
 * the positive CTA so TV and D-pad users see an immediate action without an initial arrow press.
 */
internal fun AlertDialog.focusPositiveButtonByDefault() {
    val positive = getButton(AlertDialog.BUTTON_POSITIVE)
    if (positive != null && positive.visibility == View.VISIBLE) {
        positive.makeDefaultFocus()
        positive.post {
            if (isShowing && positive.visibility == View.VISIBLE && !positive.isInTouchMode) {
                positive.requestFocus()
            }
        }
    }
}

/**
 * `focusedByDefault` is what the window restores when a key press leaves touch mode, which is the
 * moment a keyboard or D-pad user first acts on the dialog. A window already outside touch mode
 * (a TV, a session driven by keys) never passes that moment, so the button takes focus at once.
 * API 23-25 (`legacy`) has no default-focus attribute and relies on the direct request alone.
 */
private fun View.makeDefaultFocus() {
    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
        isFocusedByDefault = true
    }
    if (!isInTouchMode) {
        requestFocus()
    }
}

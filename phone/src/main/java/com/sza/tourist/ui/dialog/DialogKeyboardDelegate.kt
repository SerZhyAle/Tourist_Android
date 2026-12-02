package com.sza.tourist.ui.dialog

import android.app.Dialog
import android.view.KeyEvent
import android.view.View
import android.widget.AdapterView
import android.widget.CompoundButton
import android.widget.EditText
import com.google.android.material.chip.Chip
import com.sza.tourist.help.HelpLauncher
import com.sza.tourist.help.HelpUi
import com.sza.tourist.ui.common.input.FocusDirection
import com.sza.tourist.ui.common.input.InputAction

/**
 * Wires standard keyboard contract onto any [Dialog]:
 *  - Enter  -> [onConfirm], unless the focused view owns Enter itself (see [focusedViewOwnsEnter])
 *  - Escape -> [Dialog.dismiss]
 *  - Space  -> toggles focused [CompoundButton] or [Chip] (unless focused view is [EditText])
 *  - F1     -> [onHelp] when provided and returning true, else mapped page via [HelpUi] / [HelpLauncher]
 *
 * D-pad arrows and Tab are intentionally left to Android's native `ACTION_DOWN` focus traversal so
 * `ACTION_UP` does not double-step focus.
 */
object DialogKeyboardDelegate {

    fun applyTo(dialog: Dialog, onConfirm: () -> Unit) =
        applyTo(dialog, onHelp = null, onConfirm = onConfirm)

    /**
     * [onHelp] lets a dialog that belongs to a surface with a help page open that page on F1; it
     * returns true when it handled the key. Otherwise plain F1 opens the help page mapped for
     * [helpSurfaceId] or the host Activity via [HelpUi] / [HelpLauncher].
     */
    fun applyTo(
        dialog: Dialog,
        onHelp: (() -> Boolean)?,
        helpSurfaceId: String? = null,
        onConfirm: () -> Unit,
    ) {
        dialog.setOnKeyListener { _, keyCode, event ->
            if (event.action != KeyEvent.ACTION_UP) return@setOnKeyListener false

            when (val action = mapDialogAction(keyCode, event)) {
                InputAction.DialogPrimary -> {
                    if (focusedViewOwnsEnter(dialog)) {
                        false
                    } else {
                        onConfirm()
                        true
                    }
                }
                InputAction.DialogDismiss -> {
                    dialog.dismiss()
                    true
                }
                InputAction.ShowHelp -> {
                    if (onHelp?.invoke() == true) {
                        true
                    } else {
                        openMappedHelp(dialog, helpSurfaceId)
                    }
                }
                InputAction.ToggleSelection -> toggleFocusedControl(dialog)
                is InputAction.MoveFocus -> moveFocus(dialog, action)
                else -> false
            }
        }
    }

    /**
     * Variant for [androidx.fragment.app.DialogFragment]: wires the contract onto the
     * underlying [Dialog] via [android.content.DialogInterface.OnKeyListener] after the dialog is shown.
     * Call from [androidx.fragment.app.DialogFragment.onStart].
     */
    fun applyToDialogFragment(dialog: Dialog?, onConfirm: () -> Unit) {
        dialog ?: return
        applyTo(dialog, onConfirm)
    }

    /** Variant of [applyToDialogFragment] whose F1 can open a help page, see [applyTo]. */
    fun applyToDialogFragment(
        dialog: Dialog?,
        onHelp: (() -> Boolean)?,
        helpSurfaceId: String? = null,
        onConfirm: () -> Unit,
    ) {
        dialog ?: return
        applyTo(dialog, onHelp, helpSurfaceId, onConfirm)
    }

    /**
     * Pure key-to-action mapping matching FastMediaSorter's dialog surface (`mapDialog`), without
     * routing D-pad arrows or Tab so native framework focus traversal handles them on `ACTION_DOWN`.
     */
    internal fun mapDialogAction(keyCode: Int, event: KeyEvent): InputAction? {
        if (HelpUi.isPlainF1(event)) return InputAction.ShowHelp
        return when (keyCode) {
            KeyEvent.KEYCODE_ENTER,
            KeyEvent.KEYCODE_NUMPAD_ENTER -> InputAction.DialogPrimary
            KeyEvent.KEYCODE_ESCAPE -> InputAction.DialogDismiss
            KeyEvent.KEYCODE_SPACE -> {
                if (!event.isCtrlPressed && !event.isShiftPressed && !event.isAltPressed) {
                    InputAction.ToggleSelection
                } else {
                    null
                }
            }
            else -> null
        }
    }

    /**
     * Dialog.dispatchKeyEvent runs this listener before the window, so consuming Enter here would
     * steal the ACTION_UP that View.onKeyUp turns into a click: Enter on a focused Cancel button
     * would run the confirm action, Enter on a list row would do nothing. A focused text field is
     * the exception - Enter there is the keyboard "accept" and still confirms the dialog.
     */
    private fun focusedViewOwnsEnter(dialog: Dialog): Boolean {
        val focused = dialog.currentFocus ?: return false
        return focused !is EditText && (focused.isClickable || focused is AdapterView<*>)
    }

    private fun openMappedHelp(dialog: Dialog, helpSurfaceId: String?): Boolean {
        val host = HelpUi.hostActivity(dialog.context) ?: return false
        val target = HelpUi.targetFor(host, helpSurfaceId) ?: return false
        HelpLauncher.open(host, target)
        return true
    }

    private fun toggleFocusedControl(dialog: Dialog): Boolean {
        val focused = dialog.currentFocus ?: return false
        // Text fields need Space for text entry; dialog toggling only applies to real toggle rows.
        if (focused is EditText) return false
        return when (focused) {
            is CompoundButton,
            is Chip -> {
                focused.performClick()
                true
            }
            else -> false
        }
    }

    private fun moveFocus(dialog: Dialog, action: InputAction.MoveFocus): Boolean {
        val focused = dialog.currentFocus ?: return false
        val direction = when (action.direction) {
            FocusDirection.UP -> View.FOCUS_UP
            FocusDirection.DOWN -> View.FOCUS_DOWN
            FocusDirection.LEFT -> View.FOCUS_LEFT
            FocusDirection.RIGHT -> View.FOCUS_RIGHT
            FocusDirection.FIRST -> View.FOCUS_UP
            FocusDirection.LAST -> View.FOCUS_DOWN
            FocusDirection.NEXT -> View.FOCUS_FORWARD
            FocusDirection.PREVIOUS -> View.FOCUS_BACKWARD
        }
        val next = focused.focusSearch(direction) ?: return false
        return next.requestFocus()
    }
}

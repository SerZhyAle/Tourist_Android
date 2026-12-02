package com.sza.tourist.ui.dialog

import android.app.Dialog
import android.content.DialogInterface
import android.view.KeyEvent
import android.view.View
import android.widget.AdapterView
import android.widget.Button
import android.widget.CompoundButton
import android.widget.EditText
import com.google.android.material.chip.Chip
import io.mockk.every
import io.mockk.mockk
import io.mockk.slot
import io.mockk.verify
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * Pure JVM tests for [DialogKeyboardDelegate].
 */
class DialogKeyboardDelegateTest {

    private fun keyEvent(
        keyCode: Int,
        action: Int = KeyEvent.ACTION_UP,
        ctrl: Boolean = false,
        shift: Boolean = false,
        alt: Boolean = false,
        meta: Boolean = false,
    ): KeyEvent {
        val event = mockk<KeyEvent>()
        every { event.keyCode } returns keyCode
        every { event.action } returns action
        every { event.isCtrlPressed } returns ctrl
        every { event.isShiftPressed } returns shift
        every { event.isAltPressed } returns alt
        every { event.isMetaPressed } returns meta
        return event
    }

    private fun installDelegate(
        focused: View? = null,
        onHelp: (() -> Boolean)? = null,
        onConfirm: () -> Unit = {},
    ): Pair<Dialog, DialogInterface.OnKeyListener> {
        val dialog = mockk<Dialog>(relaxed = true)
        every { dialog.currentFocus } returns focused
        val listenerSlot = slot<DialogInterface.OnKeyListener>()
        every { dialog.setOnKeyListener(capture(listenerSlot)) } returns Unit
        DialogKeyboardDelegate.applyTo(dialog, onHelp = onHelp, onConfirm = onConfirm)
        return dialog to listenerSlot.captured
    }

    @Test
    fun `action down is never consumed`() {
        val (_, listener) = installDelegate(onConfirm = { error("must not run on ACTION_DOWN") })
        val consumed = listener.onKey(
            mockk(),
            KeyEvent.KEYCODE_ENTER,
            keyEvent(KeyEvent.KEYCODE_ENTER, action = KeyEvent.ACTION_DOWN),
        )
        assertFalse(consumed)
    }

    @Test
    fun `enter and numpad enter confirm when focus is null or EditText`() {
        var confirmCount = 0
        val (_, listenerNull) = installDelegate(focused = null) { confirmCount++ }
        assertTrue(listenerNull.onKey(mockk(), KeyEvent.KEYCODE_ENTER, keyEvent(KeyEvent.KEYCODE_ENTER)))
        assertTrue(listenerNull.onKey(mockk(), KeyEvent.KEYCODE_NUMPAD_ENTER, keyEvent(KeyEvent.KEYCODE_NUMPAD_ENTER)))

        val editText = mockk<EditText>(relaxed = true)
        val (_, listenerEdit) = installDelegate(focused = editText) { confirmCount++ }
        assertTrue(listenerEdit.onKey(mockk(), KeyEvent.KEYCODE_ENTER, keyEvent(KeyEvent.KEYCODE_ENTER)))
        assertTrue(confirmCount == 3)
    }

    @Test
    fun `enter yields when clickable non-EditText button or AdapterView holds focus`() {
        var confirmCount = 0
        val button = mockk<Button>(relaxed = true)
        every { button.isClickable } returns true
        val (_, listenerBtn) = installDelegate(focused = button) { confirmCount++ }
        assertFalse(listenerBtn.onKey(mockk(), KeyEvent.KEYCODE_ENTER, keyEvent(KeyEvent.KEYCODE_ENTER)))

        val list = mockk<AdapterView<*>>(relaxed = true)
        every { list.isClickable } returns false
        val (_, listenerList) = installDelegate(focused = list) { confirmCount++ }
        assertFalse(listenerList.onKey(mockk(), KeyEvent.KEYCODE_ENTER, keyEvent(KeyEvent.KEYCODE_ENTER)))

        assertTrue(confirmCount == 0)
    }

    @Test
    fun `escape dismisses dialog`() {
        val (dialog, listener) = installDelegate()
        assertTrue(listener.onKey(mockk(), KeyEvent.KEYCODE_ESCAPE, keyEvent(KeyEvent.KEYCODE_ESCAPE)))
        verify(exactly = 1) { dialog.dismiss() }
    }

    @Test
    fun `space toggles CompoundButton and Chip but not EditText or plain View`() {
        val checkbox = mockk<CompoundButton>(relaxed = true)
        every { checkbox.performClick() } returns true
        val (_, listenerCb) = installDelegate(focused = checkbox)
        assertTrue(listenerCb.onKey(mockk(), KeyEvent.KEYCODE_SPACE, keyEvent(KeyEvent.KEYCODE_SPACE)))
        verify(exactly = 1) { checkbox.performClick() }

        val chip = mockk<Chip>(relaxed = true)
        every { chip.performClick() } returns true
        val (_, listenerChip) = installDelegate(focused = chip)
        assertTrue(listenerChip.onKey(mockk(), KeyEvent.KEYCODE_SPACE, keyEvent(KeyEvent.KEYCODE_SPACE)))
        verify(exactly = 1) { chip.performClick() }

        val editText = mockk<EditText>(relaxed = true)
        val (_, listenerEdit) = installDelegate(focused = editText)
        assertFalse(listenerEdit.onKey(mockk(), KeyEvent.KEYCODE_SPACE, keyEvent(KeyEvent.KEYCODE_SPACE)))
        verify(exactly = 0) { editText.performClick() }

        val plainView = mockk<View>(relaxed = true)
        val (_, listenerPlain) = installDelegate(focused = plainView)
        assertFalse(listenerPlain.onKey(mockk(), KeyEvent.KEYCODE_SPACE, keyEvent(KeyEvent.KEYCODE_SPACE)))
    }

    @Test
    fun `plain F1 invokes onHelp and modified F1 is ignored`() {
        var helpCalls = 0
        val (_, listener) = installDelegate(onHelp = {
            helpCalls++
            true
        })
        assertTrue(listener.onKey(mockk(), KeyEvent.KEYCODE_F1, keyEvent(KeyEvent.KEYCODE_F1)))
        assertFalse(listener.onKey(mockk(), KeyEvent.KEYCODE_F1, keyEvent(KeyEvent.KEYCODE_F1, ctrl = true)))
        assertTrue(helpCalls == 1)
    }
}

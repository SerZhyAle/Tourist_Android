package com.sza.tourist.ui.common.widget

import android.app.Application
import android.content.Context
import android.view.ContextThemeWrapper
import android.view.View
import android.widget.TextView
import com.sza.tourist.R
import org.junit.Assert.*
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.Robolectric
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [28], application = Application::class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
class UnifiedUiComponentsTest {
    private lateinit var context: Context

    @Before fun prepare() {
        context = ContextThemeWrapper(RuntimeEnvironment.getApplication(), R.style.Theme_Tourist)
    }

    @Test fun `switch row activation emits once and silent restore emits nothing`() {
        val row = SettingsToggleRow(context)
        var calls = 0
        row.setOnCheckedChangeListener { calls++ }
        row.setCheckedSilently(true)
        assertEquals(0, calls)
        assertTrue(row.performClick())
        assertFalse(row.isChecked)
        assertEquals(1, calls)
        row.isEnabled = false
        row.performClick()
        assertFalse(row.isChecked)
        assertEquals(1, calls)
    }

    @Test fun `switch row exposes one switch with its checked state`() {
        val row = SettingsToggleRow(context)
        row.setTitle("Caption")
        row.setCheckedSilently(true)
        val info = row.createAccessibilityNodeInfo()
        assertEquals(android.widget.Switch::class.java.name, info.className.toString())
        assertTrue(info.isCheckable)
        assertTrue(info.isChecked)
    }

    @Test fun `collapsible section header starts collapsed and toggles on click`() {
        val header = CollapsibleSectionHeader(context)
        var events = 0
        var lastState = false
        header.setOnExpandedChangeListener { open ->
            events++
            lastState = open
        }
        assertFalse(header.isExpanded())
        header.findViewById<View>(R.id.csh_headerRow).performClick()
        assertTrue(header.isExpanded())
        assertTrue(lastState)
        assertEquals(1, events)
        header.findViewById<View>(R.id.csh_headerRow).performClick()
        assertFalse(header.isExpanded())
        assertFalse(lastState)
        assertEquals(2, events)
    }

    @Test fun `collapsible section header in virtual mode ignores expand clicks`() {
        val header = CollapsibleSectionHeader(context).apply { setVirtual(true) }
        var events = 0
        header.setOnExpandedChangeListener { events++ }
        assertFalse(header.findViewById<View>(R.id.csh_headerRow).isClickable)
        header.setExpanded(true)
        assertFalse(header.isExpanded())
        assertEquals(0, events)
    }

    @Test fun `settings rows expose inline help icon only when payload is set`() {
        val toggle = SettingsToggleRow(context)
        val dropdown = SettingsDropdownRow(context)
        val selection = SettingsSelectionRow(context)
        listOf<HelpableRow>(toggle, dropdown, selection).forEach { row ->
            assertFalse(row.isHelpVisible)
            row.setHelp(R.string.tooltip_prevent_sleep_title, R.string.tooltip_prevent_sleep_message)
            assertTrue(row.isHelpVisible)
            row.setHelpVisible(false)
            assertFalse(row.isHelpVisible)
            row.setHelpVisible(true)
            assertTrue(row.isHelpVisible)
        }
    }

    @Test fun `command wrapping equalizes visual rows without stretching widths`() {
        val panel = CommandFlowLayout(context)
        val short = TextView(context).apply { text = "A"; minHeight = 48 }
        val tall = TextView(context).apply { text = "Two\nlines"; minHeight = 48 }
        val next = TextView(context).apply { text = "An entire command that wraps"; minHeight = 48 }
        listOf(short, tall, next).forEach { panel.addView(it) }
        layout(panel, 220)
        assertEquals(short.height, tall.height)
        assertTrue(short.width < panel.width)
        assertTrue(next.top >= short.bottom)
        assertTrue(next.right <= panel.width)
    }

    @Test fun `large text grows switch row caption without clipping`() {
        val row = SettingsToggleRow(context)
        row.setTitle("A long translated caption with several words")
        row.findViewById<TextView>(R.id.str_title).textSize = 40f
        layout(row, 260)
        val title = row.findViewById<TextView>(R.id.str_title)
        assertTrue(title.lineCount > 1)
        assertTrue(title.height >= title.layout.height)
    }

    @Test fun `destructive dialog defaults to cancel and retains explicit destructive activation`() {
        val activity = Robolectric.buildActivity(android.app.Activity::class.java).setup().get()
        val themed = ContextThemeWrapper(activity, R.style.Theme_Tourist)
        var deletions = 0
        val dialog = com.google.android.material.dialog.MaterialAlertDialogBuilder(themed)
            .setTitle("Delete history?")
            .setNegativeButton("Cancel", null)
            .setPositiveButton("Delete") { _, _ -> deletions++ }
            .show()
        DialogCommandPolicy.apply(dialog, destructive = true)
        val cancel = dialog.getButton(android.content.DialogInterface.BUTTON_NEGATIVE)
        val confirm = dialog.getButton(android.content.DialogInterface.BUTTON_POSITIVE)
        assertTrue(cancel.hasFocus())
        assertEquals(cancel, (cancel.parent as android.view.ViewGroup).getChildAt(0))
        assertEquals(0, deletions)
        confirm.performClick()
        org.robolectric.Shadows.shadowOf(android.os.Looper.getMainLooper()).idle()
        assertEquals(1, deletions)
        activity.finish()
    }

    private fun layout(view: View, width: Int) {
        view.measure(View.MeasureSpec.makeMeasureSpec(width, View.MeasureSpec.EXACTLY),
            View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED))
        view.layout(0, 0, width, view.measuredHeight)
    }
}

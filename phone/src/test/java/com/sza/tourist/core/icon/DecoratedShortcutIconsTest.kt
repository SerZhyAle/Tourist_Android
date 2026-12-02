package com.sza.tourist.core.icon

import android.content.Context
import android.graphics.Color
import android.graphics.drawable.ColorDrawable
import androidx.core.graphics.drawable.IconCompat
import com.sza.tourist.R
import org.junit.Assert.assertEquals
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34])
class DecoratedShortcutIconsTest {

    private val context: Context get() = RuntimeEnvironment.getApplication()

    @Test
    fun `API 25 publishes a bitmap icon, not an adaptive one`() {
        val icon = DecoratedShortcutIcons.forGlyph(
            context,
            R.drawable.ic_sos,
            R.color.color_program_accent_red,
            API_25,
        )

        assertEquals(IconCompat.TYPE_BITMAP, icon.type)
    }

    @Test
    fun `API 26 and later publish an adaptive icon`() {
        val icon = DecoratedShortcutIcons.forGlyph(context, R.drawable.ic_sos, R.color.color_program_accent_red)

        assertEquals(IconCompat.TYPE_ADAPTIVE_BITMAP, icon.type)
    }

    @Test
    @GraphicsMode(GraphicsMode.Mode.NATIVE)
    fun `the API 25 shape is a 44 dp circle in a 48 dp asset`() {
        val bitmap = DecoratedShortcutIcons.render(1f, 48f, 44f, 24f, PLATE, ColorDrawable(Color.TRANSPARENT))

        assertEquals(48, bitmap.width)
        assertEquals(PLATE, bitmap.getPixel(24, 24))
        assertEquals(0, Color.alpha(bitmap.getPixel(0, 0)))
    }

    private companion object {
        const val PLATE = 0xFF1976D2.toInt()
        const val API_25 = 25
    }
}

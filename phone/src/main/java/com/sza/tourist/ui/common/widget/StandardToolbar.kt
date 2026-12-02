package com.sza.tourist.ui.common.widget

import android.content.Context
import android.content.res.ColorStateList
import android.graphics.drawable.InsetDrawable
import android.util.AttributeSet
import androidx.activity.ComponentActivity
import androidx.annotation.DrawableRes
import androidx.appcompat.content.res.AppCompatResources
import androidx.core.content.res.use
import com.google.android.material.appbar.MaterialToolbar
import com.sza.tourist.R
import com.sza.tourist.help.HelpUi

/**
 * The app's single toolbar entry point.
 *
 * Back navigation has one idiom here: [setUpNavigation] routes it through `onBackPressedDispatcher`,
 * which is the only path that honours the callbacks a host already registered.
 *
 * S4460: `app:stbTitleIcon` puts the feature glyph between the back arrow and the title, as the
 * toolbar logo. The tint is applied explicitly from `stbTitleIconTint` (set by the style) because the
 * glyph vectors carry a baked-in `colorControlNormal` tint, which reads dark on a coloured bar.
 */
class StandardToolbar @JvmOverloads constructor(
    context: Context,
    attrs: AttributeSet? = null,
    defStyleAttr: Int = androidx.appcompat.R.attr.toolbarStyle,
) : MaterialToolbar(context, attrs, defStyleAttr) {

    init {
        context.obtainStyledAttributes(attrs, R.styleable.StandardToolbar, defStyleAttr, 0).use { typedArray ->
            val iconRes = typedArray.getResourceId(R.styleable.StandardToolbar_stbTitleIcon, 0)
            if (iconRes != 0) {
                applyTitleIcon(iconRes, typedArray.getColorStateList(R.styleable.StandardToolbar_stbTitleIconTint))
            }
        }
    }

    fun setUpNavigation(activity: ComponentActivity) {
        setNavigationOnClickListener { activity.onBackPressedDispatcher.onBackPressed() }
    }

    private fun applyTitleIcon(@DrawableRes iconRes: Int, tint: ColorStateList?) {
        val icon = AppCompatResources.getDrawable(context, iconRes)?.mutate() ?: return
        tint?.let { icon.setTintList(it) }
        val gap = resources.getDimensionPixelSize(R.dimen.toolbar_title_icon_gap)
        logo = InsetDrawable(icon, 0, 0, gap, 0)
    }

    /**
     * S0014: the `?` action of CONTEXT-HELP rule 2 joins the bar when the help map gives the host screen a
     * help. A local addition to the port, kept to this one call so the file stays close to its source.
     */
    override fun onAttachedToWindow() {
        super.onAttachedToWindow()
        HelpUi.installToolbarAction(this)
    }
}

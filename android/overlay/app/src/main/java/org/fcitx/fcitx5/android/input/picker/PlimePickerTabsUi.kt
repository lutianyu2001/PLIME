/*
 * SPDX-License-Identifier: LGPL-2.1-or-later
 * SPDX-FileCopyrightText: Copyright 2026 PLIME Contributors
 */
package org.fcitx.fcitx5.android.input.picker

import android.content.Context
import android.graphics.Typeface
import android.graphics.drawable.InsetDrawable
import android.util.TypedValue
import android.view.Gravity
import android.widget.FrameLayout
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import androidx.annotation.DrawableRes
import org.fcitx.fcitx5.android.R
import org.fcitx.fcitx5.android.data.theme.PlimeSkin
import org.fcitx.fcitx5.android.data.theme.Theme
import org.fcitx.fcitx5.android.input.keyboard.radiusDrawable
import splitties.dimensions.dp
import splitties.resources.drawable
import splitties.views.dsl.core.Ui

/**
 * PLIME: the picker's categories as a column on the left, as the 仿搜狗 skin lays them out; the chosen one is drawn on
 * the keys' color. Symbol categories show a word, the others their icon or label.
 */
class PlimePickerTabsUi(override val ctx: Context, val theme: Theme, private val radius: Float) : Ui {

    private val words = mapOf(
        R.drawable.ic_baseline_access_time_24 to R.string.plime_symbol_recent,
        R.drawable.symbol_number_punctuation to R.string.plime_symbol_punctuation,
        R.drawable.symbol_bracket to R.string.plime_symbol_bracket,
        R.drawable.symbol_arrow to R.string.plime_symbol_arrow,
        R.drawable.symbol_math to R.string.plime_symbol_math,
        R.drawable.symbol_ordinal to R.string.plime_symbol_ordinal,
        R.drawable.symbol_other to R.string.plime_symbol_other,
        R.drawable.symbol_fullwidth to R.string.plime_symbol_fullwidth
    )

    /** five categories show at a time, as in the skin: its column of (255 - 6) × 227/281 points, less its insets */
    private val cellHeight = PlimeSkin.px(ctx, ((PlimeSkin.PICKER - 6f) * 227f / 281f - 4f) / 5f)

    private val column = LinearLayout(ctx).apply { orientation = LinearLayout.VERTICAL }

    override val root = ScrollView(ctx).apply {
        isVerticalScrollBarEnabled = false
        overScrollMode = ScrollView.OVER_SCROLL_NEVER
        addView(column)
    }

    private var tabs: List<FrameLayout> = listOf()
    private var selected = -1
    private var onTabClick: ((Int) -> Unit)? = null
    private var useWords = false

    fun setTabs(categories: List<PickerData.Category>) {
        column.removeAllViews()
        selected = -1
        // a symbol picker: every icon has a word
        useWords = categories.all { it.icon == 0 || it.icon in words }
        tabs = categories.mapIndexed { i, category ->
            FrameLayout(ctx).apply {
                val content = when {
                    category.icon != 0 && useWords -> label(ctx.getString(words.getValue(category.icon)))
                    category.icon != 0 -> icon(category.icon)
                    else -> label(category.label)
                }
                addView(content, FrameLayout.LayoutParams(
                    FrameLayout.LayoutParams.MATCH_PARENT, FrameLayout.LayoutParams.MATCH_PARENT, Gravity.CENTER
                ))
                setOnClickListener { onTabClick?.invoke(i) }
                column.addView(this, LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, cellHeight))
            }
        }
    }

    private fun label(text: String) = TextView(ctx).apply {
        this.text = text
        gravity = Gravity.CENTER
        isSingleLine = true
        setTextSize(TypedValue.COMPLEX_UNIT_PX, PlimeSkin.pt(ctx, 13f))
        includeFontPadding = false
        setTypeface(Typeface.DEFAULT, Typeface.NORMAL)
        setTextColor(theme.keyTextColor)
    }

    private fun icon(@DrawableRes src: Int) = ImageView(ctx).apply {
        scaleType = ImageView.ScaleType.CENTER_INSIDE
        setImageDrawable(ctx.drawable(src)!!.mutate().apply { setTint(theme.keyTextColor) })
    }

    fun activateTab(index: Int) {
        if (index == selected) return
        tabs.getOrNull(selected)?.background = null
        tabs.getOrNull(index)?.apply {
            background = InsetDrawable(radiusDrawable(radius, theme.keyBackgroundColor), PlimeSkin.px(ctx, 2f))
            root.post { root.requestChildRectangleOnScreen(column, android.graphics.Rect(left, top, right, bottom), false) }
        }
        selected = index
    }

    fun setOnTabClickListener(listener: ((Int) -> Unit)?) {
        onTabClick = listener
    }
}

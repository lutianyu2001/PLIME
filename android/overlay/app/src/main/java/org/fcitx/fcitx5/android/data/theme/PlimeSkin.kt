/*
 * SPDX-License-Identifier: LGPL-2.1-or-later
 * SPDX-FileCopyrightText: Copyright 2026 PLIME Contributors
 */
package org.fcitx.fcitx5.android.data.theme

import android.content.Context
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

/**
 * The 仿搜狗 skin's sizes. The skin gives them in iOS points for a screen 375 points wide; here they are scaled by the
 * screen's width (its shorter side), so that the keyboard has the skin's proportions on any phone.
 */
object PlimeSkin {

    private const val SCREEN_PT = 375f

    /** the keys' area */
    const val KEYS = 215f

    /** the bar above the keys: the toolbar, or the candidates */
    const val BAR = 41f

    /** the pinyin strip above the candidates */
    const val PREEDIT = 22f

    /** the symbol and emoji pages, which take the bar's place too */
    const val PICKER = 255f

    const val KEY_INSET = 1f
    const val KEY_RADIUS = 7f
    const val KEY_LOWER_EDGE = 1f

    fun pt(ctx: Context, v: Float): Float {
        val dm = ctx.resources.displayMetrics
        return v * min(dm.widthPixels, dm.heightPixels) / SCREEN_PT
    }

    /** [pt] in whole pixels, at least one for a length that is not zero */
    fun px(ctx: Context, v: Float): Int = if (v == 0f) 0 else max(1, pt(ctx, v).roundToInt())
}

/*
 * SPDX-License-Identifier: LGPL-2.1-or-later
 * SPDX-FileCopyrightText: Copyright 2026 PLIME Contributors
 */
package org.fcitx.fcitx5.android.data.theme

/**
 * PLIME's themes, the default ones: the colors of 仿搜狗, lutianyu2001's skin for Yuanshu (Hamster), its light and dark
 * variants, as far as fcitx5-android's theme can carry them. Where the skin draws a color over the system keyboard's
 * background with transparency, the color here is the one it shows, blended over that background: iOS's #D1D4D9 in
 * light mode, and in dark mode the skin's own navy under the keys and iOS's #222222 under the bar (backgroundColor).
 *
 * Three things of the skin a theme has no color for are drawn for these themes only: the first candidate on the
 * skin's accent (preferredBackgroundColor), the toolbar's icons in the skin's toolbar color, and the function keys'
 * text and icons in the letters' color (fcitx5-android draws them in the grey of the symbols on the keys).
 */
object PlimeTheme {

    val Light = Theme.Builtin(
        name = "PlimeLight",
        isDark = false,
        backgroundColor = 0xffd1d4d9,
        barColor = 0xffd1d4d9,
        keyboardColor = 0xffd1d4d9,
        keyBackgroundColor = 0xffffffff,
        keyTextColor = 0xff000000,
        candidateTextColor = 0xff000000,
        candidateLabelColor = 0xff000000,
        candidateCommentColor = 0xff000000,
        altKeyBackgroundColor = 0xff999cbc,
        altKeyTextColor = 0xff838383,
        accentKeyBackgroundColor = 0xff61649f,
        accentKeyTextColor = 0xffffffff,
        keyPressHighlightColor = 0x40000000,
        keyShadowColor = 0xff88898d,
        popupBackgroundColor = 0xff61649f,
        popupTextColor = 0xffffffff,
        spaceBarColor = 0xffffffff,
        dividerColor = 0x1f000000,
        clipboardEntryColor = 0xffffffff,
        genericActiveBackgroundColor = 0xff61649f,
        genericActiveForegroundColor = 0xffffffff
    )

    val Dark = Theme.Builtin(
        name = "PlimeDark",
        isDark = true,
        backgroundColor = 0xff222222,
        barColor = 0xff222222,
        keyboardColor = 0xff1a1a2e,
        keyBackgroundColor = 0xff2a2a45,
        keyTextColor = 0xffffffff,
        candidateTextColor = 0xffffffff,
        candidateLabelColor = 0xffffffff,
        candidateCommentColor = 0xffffffff,
        altKeyBackgroundColor = 0xff1f1f36,
        altKeyTextColor = 0xffb6b7b9,
        accentKeyBackgroundColor = 0xff4b4f96,
        accentKeyTextColor = 0xffffffff,
        keyPressHighlightColor = 0x33ffffff,
        keyShadowColor = 0xff15152a,
        popupBackgroundColor = 0xff4b4f96,
        popupTextColor = 0xffffffff,
        spaceBarColor = 0xff2a2a45,
        dividerColor = 0x1fffffff,
        clipboardEntryColor = 0xff2a2a45,
        genericActiveBackgroundColor = 0xff4b4f96,
        genericActiveForegroundColor = 0xffffffff
    )

    fun isPlime(theme: Theme) = theme.name == Light.name || theme.name == Dark.name

    /** Enter when the text field asks for an action (前往, 搜索, 发送, 完成), in both variants */
    val returnActionColor = 0xff1a3a8a.toInt()

    /** the number pad's column of symbols: dark, the function keys' color; light, the skin's lighter #979FAF80 */
    fun symbolColumnColor(theme: Theme) = if (theme.name == Light.name) 0xffb4b9c4.toInt() else theme.altKeyBackgroundColor

    /** the symbols in that column: #E4EAF0 in dark mode */
    fun symbolColumnTextColor(theme: Theme) = if (theme.name == Dark.name) 0xffe4eaf0.toInt() else theme.keyTextColor

    /** whether the first candidate of the candidate bar is drawn on genericActiveBackgroundColor */
    fun highlightsFirstCandidate(theme: Theme) = isPlime(theme)

    /** the text and icons of function keys (shift, backspace, ?123...): black or white as the skin has them */
    fun functionKeyColor(theme: Theme) = if (isPlime(theme)) theme.keyTextColor else theme.altKeyTextColor

    /** the toolbar's icon color, or null for the theme's own (altKeyTextColor) */
    fun toolbarIconColor(theme: Theme): Int? = when (theme.name) {
        Light.name -> 0xff61649f.toInt()
        Dark.name -> 0xffe5e5e5.toInt()
        else -> null
    }
}

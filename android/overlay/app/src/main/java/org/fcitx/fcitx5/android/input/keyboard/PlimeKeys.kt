/*
 * SPDX-License-Identifier: LGPL-2.1-or-later
 * SPDX-FileCopyrightText: Copyright 2026 PLIME Contributors
 */
package org.fcitx.fcitx5.android.input.keyboard

import android.graphics.Typeface
import androidx.annotation.DrawableRes
import androidx.annotation.StringRes
import org.fcitx.fcitx5.android.R
import org.fcitx.fcitx5.android.core.FcitxKeyMapping
import org.fcitx.fcitx5.android.core.KeySym
import org.fcitx.fcitx5.android.data.InputFeedbacks
import org.fcitx.fcitx5.android.data.theme.PlimeTheme
import org.fcitx.fcitx5.android.data.theme.Theme
import org.fcitx.fcitx5.android.data.prefs.ManagedPreferenceEnum
import org.fcitx.fcitx5.android.input.keyboard.KeyDef.Appearance.Border
import org.fcitx.fcitx5.android.input.keyboard.KeyDef.Appearance.Variant
import org.fcitx.fcitx5.android.input.picker.PickerWindow
import org.fcitx.fcitx5.android.utils.appContext

/*
 * The keys of PLIME's keyboards, laid out as in the 仿搜狗 skin.
 */

/**
 * A key as the skin draws it, in the skin's points ([org.fcitx.fcitx5.android.data.theme.PlimeSkin]): [inset] around
 * the key, and the centers of its labels as fractions of the key inside that inset. The main label is the key's text
 * size; the small one, at the top left of a letter, is [altSize]. An icon's box is [iconSize] square.
 */
data class PlimeKeySkin(
    val inset: Float = 1f,
    val centerX: Float = 0.5f,
    val centerY: Float = 0.5f,
    val altSize: Float = 9f,
    val altX: Float = 0.25f,
    val altY: Float = 0.2f,
    val iconSize: Float = 0f
)

internal fun <T : KeyDef> T.skin(skin: PlimeKeySkin) = apply { appearance.skin = skin }

/** a key of the number pad: 2 points around it, as the skin has them */
fun plimeNumKey(text: String, sym: Int, percentWidth: Float) =
    NumPadKey(text, sym, 20f, percentWidth).skin(PlimeKeySkin(inset = 2f))

/** shift and backspace, with icons of the skin's size */
fun plimeCapsKey() = CapsKey().skin(PlimeKeySkin(iconSize = 22f))
fun plimeBackspaceKey(percentWidth: Float = 0.15f) = BackspaceKey(percentWidth).skin(PlimeKeySkin(iconSize = 19.3f))

private fun str(@StringRes id: Int) = appContext.getString(id)

/** a letter whose swipe types [swipe] and shows [swipeLabel] (“ and ” type the same ") */
class PlimeLetterKey(
    val character: String,
    val swipe: String,
    val swipeLabel: String = swipe
) : KeyDef(
    Appearance.AltText(
        displayText = character,
        altText = swipeLabel,
        textSize = 18f
    ),
    setOf(
        Behavior.Press(KeyAction.FcitxKeyAction(character)),
        // the skin types the digits as they are and sends the other symbols through Rime, which makes them full-width;
        // either goes in after the first candidate while Rime composes (so - does not turn rime-ice's page)
        Behavior.Swipe(
            if (swipe.all { it.isDigit() }) KeyAction.CommitAction(swipe) else KeyAction.PlimeSymbolAction(swipe)
        )
    ),
    arrayOf(
        Popup.AltPreview(character, swipeLabel),
        Popup.Keyboard.Preset(character)
    )
)

/** 。 to type a period, swiped up ， to type a comma; Rime turns them into full-width ones in Chinese */
class PlimePeriodKey : KeyDef(
    Appearance.AltText(
        displayText = "。",
        altText = "，",
        textSize = 18f,
        percentWidth = 0.1f,
        viewId = R.id.button_plime_period
    ).apply { skin = PlimeKeySkin(centerX = 0.64f, centerY = 0.45f, altSize = 16f, altX = 0.6f, altY = 0.3f) },
    setOf(
        Behavior.Press(KeyAction.FcitxKeyAction(".")),
        Behavior.Swipe(KeyAction.FcitxKeyAction(","))
    ),
    arrayOf(
        Popup.AltPreview("。", "，"),
        // held: the emoji, emoticon, quick phrase and Unicode pickers, which the comma key held in fcitx5-android
        Popup.Menu(
            arrayOf(
                Popup.Menu.Item("Emoji", R.drawable.ic_baseline_tag_faces_24, KeyAction.PickerSwitchAction()),
                Popup.Menu.Item(
                    "Emoticon", R.drawable.ic_baseline_emoji_symbols_24,
                    KeyAction.PickerSwitchAction(PickerWindow.Key.Emoticon)
                ),
                Popup.Menu.Item("QuickPhrase", R.drawable.ic_baseline_format_quote_24, KeyAction.QuickPhraseAction),
                Popup.Menu.Item("Unicode", R.drawable.ic_logo_unicode, KeyAction.UnicodeAction)
            )
        )
    )
)

/** a grey function key with a label */
class PlimeTextKey(
    text: String,
    action: KeyAction,
    percentWidth: Float,
    textSize: Float = 15f,
    viewId: Int = -1,
    soundEffect: InputFeedbacks.SoundEffect = InputFeedbacks.SoundEffect.Standard,
    repeat: Boolean = false
) : KeyDef(
    Appearance.Text(
        displayText = text,
        textSize = textSize,
        textStyle = Typeface.NORMAL,
        percentWidth = percentWidth,
        variant = Variant.Alternative,
        viewId = viewId,
        soundEffect = soundEffect
    ),
    if (repeat) setOf(Behavior.Press(action), Behavior.Repeat(action)) else setOf(Behavior.Press(action))
) {
    companion object {
        fun back(to: String, percentWidth: Float) =
            PlimeTextKey(str(R.string.plime_key_back), KeyAction.LayoutSwitchAction(to), percentWidth)

        fun space(percentWidth: Float) = PlimeTextKey(
            str(R.string.plime_key_space),
            KeyAction.SymAction(KeySym(FcitxKeyMapping.FcitxKey_space)),
            percentWidth,
            soundEffect = InputFeedbacks.SoundEffect.SpaceBar
        )
    }
}

/** a grey function key with an icon */
class PlimeImageKey(
    @DrawableRes icon: Int,
    action: KeyAction,
    percentWidth: Float,
    viewId: Int = -1
) : KeyDef(
    Appearance.Image(
        src = icon,
        percentWidth = percentWidth,
        variant = Variant.Alternative,
        viewId = viewId
    ),
    setOf(Behavior.Press(action))
)

/**
 * 中/英 in the globe's place: the language typed now large at the top left, the other small at the bottom right.
 * [TextKeyboard] swaps them; a tap switches Rime between Chinese and English (its ascii_mode).
 */
class PlimeLanguageKey : KeyDef(
    Appearance.AltText(
        displayText = "中",
        altText = "英",
        textSize = 18f,
        percentWidth = 0.1f,
        variant = Variant.Alternative,
        viewId = R.id.button_lang
    ).apply { skin = PlimeKeySkin(centerX = 0.38f, centerY = 0.38f, altSize = 10f, altX = 0.7f, altY = 0.7f) },
    setOf(
        Behavior.Press(KeyAction.PlimeLatinToggleAction),
        Behavior.LongPress(KeyAction.ShowInputMethodPickerAction)
    )
)

/** Enter with a label: 确认, or what the text field asks for (前往, 搜索, 发送, 完成) */
class PlimeReturnKey(percentWidth: Float) : KeyDef(
    Appearance.Text(
        displayText = str(R.string.plime_return_enter),
        textSize = 15f,
        percentWidth = percentWidth,
        variant = Variant.Alternative,
        border = Border.Special,
        viewId = R.id.button_return,
        soundEffect = InputFeedbacks.SoundEffect.Return
    ).apply { skin = PlimeKeySkin(centerY = 0.47f) },
    setOf(Behavior.Press(KeyAction.SymAction(KeySym(FcitxKeyMapping.FcitxKey_Return))))
) {
    companion object {
        /**
         * Shows on [view] the label and colors for the return key drawable fcitx5-android chose for the text field
         * ([org.fcitx.fcitx5.android.input.broadcast.ReturnKeyDrawableComponent]).
         */
        /** [newline]: the number pad's Enter, which reads 换行 whatever the text field asks for */
        /** the labels of the skin's English keyboard, which are English whatever the system's language */
        private val English = mapOf(
            R.string.plime_return_enter to "Enter", R.string.plime_return_go to "Go",
            R.string.plime_return_search to "Search", R.string.plime_return_send to "Send",
            R.string.plime_return_done to "Done"
        )

        fun update(
            view: TextKeyView, theme: Theme, @DrawableRes drawable: Int, newline: Boolean = false,
            latin: Boolean = false
        ) {
            val label = if (newline) R.string.plime_return_newline else when (drawable) {
                R.drawable.ic_baseline_arrow_forward_24, R.drawable.ic_baseline_keyboard_tab_24 -> R.string.plime_return_go
                R.drawable.ic_baseline_search_24 -> R.string.plime_return_search
                R.drawable.ic_baseline_send_24 -> R.string.plime_return_send
                R.drawable.ic_baseline_done_24 -> R.string.plime_return_done
                else -> R.string.plime_return_enter
            }
            val action = label != R.string.plime_return_enter && label != R.string.plime_return_newline
            view.mainText.text = English[label]?.takeIf { latin } ?: view.context.getString(label)
            val bkg = when {
                !PlimeTheme.isPlime(theme) -> theme.accentKeyBackgroundColor
                action -> PlimeTheme.returnActionColor
                else -> theme.altKeyBackgroundColor
            }
            val fg = when {
                !PlimeTheme.isPlime(theme) -> theme.accentKeyTextColor
                action -> 0xffffffff.toInt()
                else -> PlimeTheme.functionKeyColor(theme)
            }
            view.setKeyBackgroundColor(bkg)
            view.mainText.setTextColor(fg)
        }
    }
}

/** a key that only takes room, under a view laid over it */
class PlimeSpacerKey(percentWidth: Float) : KeyDef(
    Appearance.Text(
        displayText = "",
        textSize = 16f,
        percentWidth = percentWidth,
        border = Border.Off
    ),
    setOf()
)

/** Which keys a sideways slide that moves the caret starts on */
enum class PlimeCaretSlide(override val stringRes: Int) : ManagedPreferenceEnum {
    LettersAndSpace(R.string.plime_caret_slide_letters),
    SpaceOnly(R.string.plime_caret_slide_space),
    Off(R.string.plime_caret_slide_off)
}

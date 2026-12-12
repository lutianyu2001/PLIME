# PLIME for Android

PLIME's Android app is fcitx5-android 0.1.3 (the newest release, 2026-07-26) with its Rime addon built into the app
itself, rime-ice with PinyinLM, and one model. Installing one APK is all it takes: the Rime data and the model come
with the app as Rime's shared data, the app makes Rime the default input method on its first start, Rime deploys it,
and PinyinLM's sentence is the first candidate. The schema is shown as PLIME. Rime's user directory
(`Android/data/io.github.lutianyu2001.plime/files/data/rime`) keeps only what is the user's: the user dictionary,
sync, and a `rime_ice.custom.yaml` of their own, which applies on top of PLIME's configuration. The keyboard is laid
out and colored as 仿搜狗, a skin lutianyu2001 made for 元书 (Hamster) (see The keyboard, below).

There is one APK per model, both for arm64-v8a:

| APK | Model | Lua under librime-lua | Size |
|---|---|---|---|
| `plime-<VERSION>-android-arm64-standard.apk` | Standard, 4x384 with its n-gram table (58.6 MB) | Lua 5.4, fcitx5-android's own | 113.6 MB |
| `plime-<VERSION>-android-arm64-large.apk` | Large, 12x512 without a table (22.1 MB) | LuaJIT 2.1, built here | 84.3 MB |

The user chooses the model by the APK they download. Both have the same package name
(`io.github.lutianyu2001.plime`) and signing key, so installing the other one over it switches the model and
keeps the user's own Rime data. Two APKs and not a setting inside one: the Rime addon links one Lua, so an app
offering both would carry two builds of the addon and both models (about 190 MB), and switching would restart the
input method; a choice made when downloading costs the user nothing more and gives the smaller download.

## The keyboard

- **Letters**: QWERTY, shown in the case Shift sets. Swiping up on a key types the small symbol at its top left: the
  digits on the top row, `~ / : ; ( ) @ “ ”` on the second, `- _ # ? ! , *` on the third. While pinyin is being typed,
  the first candidate goes in before the symbol (only what comes before the caret, when it was moved), and opening the
  number pad puts it in too. In English the letters are larger and the period key shows `,` above `.`, as the skin's
  English keyboard does.
- **Moving the caret**: slide sideways on a letter or the space bar. While pinyin is being typed the caret moves through
  it and the candidates follow, the pinyin before the caret split into syllables and the letters after it as typed;
  otherwise the cursor moves through the text, one character a step. A slide begins 30 points from where the finger went
  down and steps every 15 points after the first 45; once it has begun, the key is not typed. The keyboard settings'
  横滑移动光标 (Slide sideways to move the caret) choose where a slide starts: letters and the space bar, the space bar only,
  or nowhere.
- **Bottom row**: `123` opens the number pad; `。` types a period (。 in Chinese) and, swiped up, a comma, and held
  opens emoji, emoticons, quick phrases and Unicode; the space bar shows the schema's name; the 中/英 key switches
  between Chinese and English, the language you type in shown large, and held lists the input methods; Enter is grey
  and says 确认, or dark blue and says what the text field asks for (前往, 搜索, 发送, 完成; in English Enter, Go,
  Search, Send, Done). Enter or 中/英 while pinyin is being typed puts in the letters typed, without the spaces the
  strip shows between syllables (with the caret moved, Enter puts in the letters before it).
- **Number pad**: the digits in a 3×3 pad, a column of symbols on the left that scrolls, `=`, `.`, `#+=` for the
  symbols, 返回 to go back, 空格, and 换行.
- **Symbols**: 元书's categories in a column on the left (常用, the symbols you used last followed by the most common
  ones, then 中文, 英文, 网络, 数学 and the rest), the symbols on the right, turned page by page with the arrows
  below; in 常用, 中文, 英文 and 数学 a small 全 marks the full-width ones. Typing one goes back to the keyboard; the
  lock keeps the symbols open. Emoji and emoticons are laid out alike.
- **Candidates**: the first one on violet; the arrow on the right opens the rest, with 返回, backspace and page keys
  beside them. The pinyin being typed is shown on a strip above.
- **Switches**: `>` at the left of the candidate bar opens the toolbar, and its `⋯` the switches of the schema,
  named and drawn as PLIME Web shows them, each with its present state: 中英文标点 (。 / ,), 简繁切换 (简 / 繁),
  emoji 候选 (😑 / 😄), 全半角 (🌙 / 🌕), and rime-ice's 正常 / 单字 (single-character priority when looking words
  up by components). Emoji candidates start off; what you choose for these switches is kept when the app restarts.
  PLIME there opens Rime's menu: the schemas, 重新部署 and 同步. Chinese and English are switched with the 中/英 key.
- **Colors and sizes**: the PLIME theme, light or dark as the system is (PlimeLight and PlimeDark, first in the app's
  theme list; fcitx5-android's own themes stay there to choose). Keys shrink a little while pressed. The keyboard has
  the skin's proportions on any phone: its sizes are 元书's points, scaled by the screen's width.

## Building

```sh
android/build.sh <OUT_DIR> [standard|large]...
```

On Linux x86_64. It needs the Android SDK at `~/Android/Sdk` (or `ANDROID_HOME`) with what fcitx5-android 0.1.3
builds with:

```sh
sdkmanager --install "ndk;28.0.13004108" "cmake;3.31.6" "platforms;android-36" "build-tools;36.1.0"
```

and pixi, which provides from `android/pixi.toml` OpenJDK 25, extra-cmake-modules and gettext (OpenJDK, not GraalVM:
GraalVM 24's jlink fails in the Android Gradle plugin's JDK image transform). The APKs are signed with PLIME's key,
which the script reads from pass (`SIGNING_KEY/plime/android-keystore`, base64 of a PKCS12 keystore with the alias
`plime`, and `SIGNING_KEY/plime/android-password`). `VERSION` sets the version (default 0.1.0). The header of
`build.sh` lists its steps; everything it builds goes under `build/android/`.

## How it is built

- **fcitx5-android**: the tag 0.1.3 with its submodules, changed by `patches/0001-plime.patch` and the files of
  `overlay/`:
  - `app/build.gradle.kts`: the package name `io.github.lutianyu2001.plime` and the name PLIME, so that it installs
    beside fcitx5-android and is not taken for it; the CMake target `rime` built with the app; the Rime data with the
    chosen model (`-PplimeRimeData`, passed on as `-DPLIME_RIME_DATA`); for Large, `-DPLIME_RIME_PREFIX` (below); and
    the link
    `usr/share/rime-data/opencc` to `usr/share/opencc` that the Rime plugin's own data descriptor makes.
  - `app/src/main/cpp/CMakeLists.txt`: adds `plugin/rime/src/main/cpp` as a subdirectory. Its addon library
    (`librime.so`, with librime linked in statically) goes into the app's native libraries, its `rime.conf` files and
    translations into the app's assets, and its Rime shared data (rime-prelude, rime-essay, luna-pinyin, stroke) into
    `usr/share/rime-data`, which fcitx5-android copies out of the APK as it does all its data, and replaces when an
    update changes it. Upstream ships the
    addon as a separate plugin APK; built in, no second APK and no plugin discovery is needed.
  - `plugin/rime/src/main/cpp/CMakeLists.txt`: with `PLIME_RIME_PREFIX`, links that librime and its LuaJIT instead of
    the prebuilt librime and Lua 5.4. With `PLIME_RIME_DATA`, installs that directory into `usr/share/rime-data` as
    well, its `default.yaml` (rime-ice's) in place of the addon's, and its `opencc/` into `usr/share/opencc`, which
    `rime-data/opencc` links to.
  - `Fcitx.kt` and `overlay/.../PlimeData.kt`: before fcitx starts, `PlimeData.setUp` writes fcitx's profile with
    Rime first and the US keyboard second while there is none (the first start). When the Rime user directory holds a
    `.plime-files`, the list an earlier PLIME left after copying its data there, it removes the files listed, since
    they would take the place of the shared ones (and that copy's `rime_ice.custom.yaml` would apply PLIME's patch a
    second time). Once, it removes `var/option/emoji` from the user directory's `user.yaml`, a choice saved while
    rime-ice turned emoji on at every session, and leaves `.plime-emoji-off` to say it did. `Fcitx.kt` also gives
    fcitx the `fcitx5-rime` translation domain.
  - The theme (`overlay/.../PlimeTheme.kt`, `ThemeManager.kt`, `ThemePrefs.kt`): PlimeLight and PlimeDark are the
    default light and dark themes, with the skin's colors; where the skin draws a key with transparency over the
    system's keyboard background, the theme has the color it shows (under the bar that is iOS's keyboard grey, under the
    keys the skin's own color). The defaults also follow the skin: key borders on (the keys' lower edge), a corner
    radius of 7 and margins of 1, the swipe symbols at the top left of the keys (a new position, `TopLeft`), and typed
    by a swipe up (`AppPrefs.kt`). Under these two themes only, `CandidateItemUi.kt`, `HorizontalCandidateComponent.kt`
    and `HorizontalCandidateViewAdapter.kt` draw the candidates as the skin's pills, the first on the theme's active
    color, without dividers; `ToolButton.kt` gives the toolbar's icons the skin's toolbar color and `CandidateUi.kt`
    sizes the expand arrow; `KeyView.kt` draws the function keys' text and icons in the letters' color, where
    fcitx5-android uses the grey of the symbols; `PreeditComponent.kt` and `PreeditUi.kt` draw the pinyin on the skin's
    strip with its caret, at 12 points as 元书 draws it where the skin says 16; `PickerWindow.kt` lets the symbol and
    emoji pages take the bar's place; and `BaseKeyboard.kt` with `CustomGestureView.kt` moves the caret by sideways
    slides on the letters and the space bar, a Left or Right to fcitx a step, where the setting `caretSlide`
    (`AppPrefs.kt`, in place of the space bar's switch) lets it.
  - The sizes, for every theme (`overlay/.../PlimeSkin.kt`): what the skin gives in iOS points for a screen 375 points
    wide is scaled by the screen's shorter side. `KeyView.kt` counts the keys' radius, margins, lower edge and text
    sizes in them and centers each label where the skin does (`PlimeKeySkin` in `PlimeKeys.kt`, set on a key's
    `KeyDef.Appearance`); `InputView.kt` makes the keys upright 215 points tall at the default height setting (30%),
    scaled with it, and the bar 41 (`KawaiiBarComponent.kt`, `IdleUi.kt`, `NumberRow.kt`).
  - The layouts, for every theme (`overlay/.../PlimeKeys.kt` holds the keys): `TextKeyboard.kt` takes the skin's swipe
    symbols and bottom row, with the 中/英 key (`KeyAction.PlimeLatinToggleAction`, which `CommonKeyActionListener.kt`
    turns into Rime's Latin Mode, or while Rime composes into a Shift_L press and release, rime-ice's switch key that
    puts in the letters typed) and the skin's English keyboard while Rime types English, `NumberKeyboard.kt` is the
    skin's number pad, `PickerLayout.kt`, `PickerWindow.kt`, `PickerPageUi.kt`, `PickerPagesAdapter.kt` and
    `overlay/.../PlimePickerTabsUi.kt` its symbol and emoji keyboards (the pages turn vertically; symbols 5 to a row and
    4 rows to a page; `PickerPageUi.kt` marks the full-width ones with 全), and `ExpandedCandidateLayout.kt` its column
    beside the candidates. The symbols and their categories are the skin's, in `overlay/.../PlimeSymbols.kt`, which
    `android/symbols.py <SKIN.cskin>` writes from the skin's `symbolic_portrait.yaml`, with the symbols to mark (run it
    again when the skin's symbols change). `KeyView.kt` shrinks a pressed key to 0.87 (none when the app's animations
    are off) and recolors Enter by the field's action. The skin's toolbar and its panel of 元书's own functions are not
    taken. `StatusAreaEntry.kt` and `StatusAreaEntryUi.kt` give Rime's switches PLIME Web's names (`plime_switch_*`)
    with the present state as their icon, where fcitx5-android shows fcitx5-rime's "简 → 繁".
- **librime, Standard**: fcitx5-android's prebuilt one: librime 1.16.1 (de4700e9) with librime-lua 68f9c364,
  librime-octagram and librime-predict merged in, on Lua 5.4, as fcitx5-android's prebuilder
  (eb156443) builds it with NDK 28.0.13004108 for API 23.
- **librime, Large**: `build-rime-luajit.sh` builds the same librime, librime-lua, librime-octagram and
  librime-predict commits with the prebuilder's patches and the same prebuilt dependencies (boost, glog, yaml-cpp,
  leveldb, marisa, opencc), but librime-lua against LuaJIT (the v2.1 branch at b82d612, 2026-11-28),
  cross-compiled for arm64 with the same NDK and API level. The two APKs thus run the same Rime and differ only in
  the Lua. LuaJIT's JIT works on Android arm64: a model step of the Large model at position 30 (`luajit` built from
  the same source, run on the phone) takes 8.63 ms on the Mate X2's cpu7 (Cortex-A77, 3.13 GHz) and 11.64 ms on
  cpu6 (2.54 GHz), against 9.11 ms for LuaJIT 2.1 on one core of this machine (Ryzen 9 5950X, under other load).
- **The Rime data**: `data/build.sh`'s output as it is (`build/data/rime/`), with the chosen model as
  `pinyinlm.safetensors` beside it, in `build/android/rime-data-<model>/`; `build.sh` empties the app's
  `assets/usr/share/rime-data` before each model's build, so that nothing of the other model stays.

## Testing on a phone

`test/time-phone.sh <CASES.tsv> <OUT_DIR>` measures PinyinLM's per-key time in the app as it is typed on the
on-screen keyboard: it turns on the plugin's timing log with a `rime_ice.custom.yaml` of its own in the user
directory (and stops when the user directory already has one), restarts the app, taps each case on fcitx5-android's
keyboard and commits it with the space bar (`test/type-phone.py`, through PinyinLM's E14 tapper into E14's one-field
app), pulls the log and removes the file again.

Results on a Huawei Mate X2 (Kirin 9000, Android 10, over USB adb) on 2026-12-11, the APKs of 0.1.0 built with
the Rime data of PinyinLM bb27bde (the plugin of f633a9d, built since, differs only in reading the user's phrases at
start), the 100 timing
cases of PinyinLM (`experiments/scratch-c2b6707c/v29/macs/test100-e20.tsv`, 2,665 keys), the plugin's own time a key
(`os.clock()`), keys whose input has at least 5 letters; the raw files are in `test/results/2026-12-11-mate-x2/`:

| APK | keys | mean | median | p95 | p99 | max | over 100 ms | battery |
|---|---|---|---|---|---|---|---|---|
| Standard | 2,265 | 46.9 | 48.5 | 76.0 | 89.3 | 111.6 | 0.35% | 33.0 to 35.0 °C |
| Large | 2,265 | 53.9 | 55.2 | 87.5 | 107.7 | 206.8 | 2.03% | 35.0 to 37.0 °C |

Standard stays within PinyinLM's limit (p99 of at most 100 ms a key); Large does not on this phone. Its slow keys are
those of long inputs (4.35% over 100 ms at 20 to 29 letters, 4.71% at 30 or more), not of a warmer phone (the run's last
quarter was its fastest). The cases committed the same text in both runs for 76 of the 100 cases.

On a fresh install of the Standard APK (`test/results/2026-12-11-mate-x2/standard-first-start.jpg`), after the
set-up wizard's two steps (enable PLIME, choose it), `nihao`, `ngshide`, `woxiangchifanle` and
`jintiantianqizhenhao` committed 你好, 嗯是的, 我想吃饭了 and 今天天气真好 (the expected first candidates of
`tests/smoke.sh`); so did the Large APK installed over it.

## Licences

fcitx5-android and fcitx5-rime are LGPL-2.1-or-later, librime BSD-3-Clause, librime-lua BSD-3-Clause, LuaJIT MIT,
Lua MIT, rime-ice GPL-3.0; the app as a whole is GPL-3.0, like PLIME. Its source is fcitx5-android 0.1.3
(https://github.com/fcitx5-android/fcitx5-android/tree/0.1.3) with this directory's patch and overlay, and the
commits `build-rime-luajit.sh` names.

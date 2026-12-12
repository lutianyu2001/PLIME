# PLIME for iOS

PLIME is a Chinese input method: you type pinyin, and PinyinLM, a small language model that runs on the phone, turns it
into whole sentences, with rime-ice's dictionary behind it. On iOS it is an app that brings one keyboard, also named
PLIME, laid out as 仿搜狗, a skin lutianyu2001 made for 元书 (Hamster). Needs iOS 16.3 or later. It works without a
network connection.

It has PLIME's Standard model only: iOS does not let an app use LuaJIT's compiler, and without it the Large model takes
longer than 100 ms for most keys.

## Installing

`plime-<VERSION>-ios.ipa` is not signed, and iOS runs only signed apps. [SideStore](https://sidestore.io) or
[AltStore](https://altstore.io) signs it on your behalf with your own Apple ID, a free one too; set one of them up
first, as its site says.

1. Download `plime-<VERSION>-ios.ipa` on the phone, and in SideStore or AltStore open My Apps, tap + and choose it.
2. In iOS's Settings, General, Keyboard, Keyboards, tap Add New Keyboard… and choose PLIME.
3. Tap a text field, hold the globe key and choose PLIME.

It types at once: nothing has to be downloaded or deployed, and it does not need Full Access. With a free Apple ID the
signature lasts 7 days: SideStore or AltStore renews it when you refresh the app there. To update, install the newer
IPA over the old one; what PLIME learned stays. To uninstall, delete the app: what the keyboard learned goes with it.

### Changing settings

The PLIME app has the settings, among them 键盘, 横滑移动光标. An app signed by SideStore or AltStore shares no files with
its keyboard, so a change reaches the keyboard only when you sync it:

1. Once: in iOS's Settings, General, Keyboard, Keyboards, PLIME, turn on Allow Full Access.
2. After each change: in the PLIME app tap 同步配置 (Sync config), switch to the PLIME keyboard if another one shows, and
   wait until it says 键盘已同步 (keyboard synced).

清除数据并重新同步 (Clear data and sync again), shown on the keyboard then, also deletes the words it has learned.

Full Access is also what lets the keyboard open the PLIME app and keep a clipboard history. An app signed with a paid
developer account and the App Group `group.io.github.lutianyu2001.plime` needs no syncing.

内存 (Memory) in the app shows how much memory the keyboard uses, its highest so far, and iOS's limit, as of the last
sync.

## The keyboard

- **Letters**: QWERTY. Swiping up on a key, or holding it, types the small symbol at its top left: the digits on the top
  row, `~ / : ; ( ) @ “ ”` on the second, `- _ # ? ! , *` on the third. While pinyin is being typed, the first candidate
  goes in before the symbol. In English the letters are larger and the period key shows `,` above `.`.
- **Moving the caret**: slide sideways on a letter or the space bar. While pinyin is being typed the caret moves through
  it and the candidates follow, the pinyin before the caret split into syllables and the letters after it as typed;
  otherwise the cursor moves through the text, one character a step. A slide begins 30 points from where the finger
  went down and steps every 15 points, the first at 45. Once it has begun, the key is not typed, and swiping up does
  nothing until the finger is lifted. The app's settings say where a slide can begin: 键盘, 横滑移动光标, with 字母和空格 (as
  installed), 仅空格 and 关闭.
- **Bottom row**: `123` opens the number pad; `。` types a period (。 in Chinese) and, swiped up, a comma, and held opens
  quick phrases and Unicode; the space bar shows the schema's name; the 中/英 key switches between Chinese and English,
  the language you type in shown large, and held lists the input methods; Enter is grey and says 确认, or dark blue and
  says what the text field asks for (前往, 搜索, 发送, 完成; in English Enter, Go, Search, Send, Done). Enter or 中/英
  while pinyin is being typed puts in the letters typed, without the spaces shown between syllables (with the caret
  moved, Enter puts in the letters before it). The globe below the keyboard is iOS's own and goes to your other
  keyboards, emoji among them; pinyin not yet committed is dropped then.
- **Number pad**: the digits in a 3×3 pad, a column of symbols on the left that scrolls, `=`, `.`, `#+=` for the
  symbols, 返回 to go back, 空格 and 换行.
- **Symbols**: 元书's categories in a column on the left (常用, the symbols you used last followed by the most common
  ones, then 中文, 英文, 网络, 数学 and the rest), the symbols on the right, turned page by page with the arrows below;
  in 常用, 中文, 英文 and 数学 a small 全 marks the full-width ones. Typing one goes back to the keyboard; the lock keeps
  the symbols open.
- **Candidates**: the first one on violet; the arrow on the right opens the rest, with 返回, backspace and page keys
  beside them. The pinyin being typed is shown on a strip above, not in the text field.
- **Toolbar**: undo, redo, text editing, the clipboard, `⋯` and closing the keyboard. `⋯` has the switches of the
  schema, named as PLIME Web names them, each with its present state: 中英文标点 (。 / ,), 简繁切换 (简 / 繁), emoji 候选 (😑 / 😄),
  全半角 (🌙 / 🌕), and rime-ice's 正常 / 单字. PLIME there opens Rime's menu of schemas.
- **Colors and sizes**: light or dark as the system is. Keys shrink a little while pressed, unless Reduce Motion is on.
  The sizes are the skin's points on any iPhone; on an iPad, what is on the keys grows with them.

The keys' labels are in the language being typed; the names behind `⋯` are in the system's.

### Other than on Android

- The strip below the keyboard, with iOS's globe and microphone, is drawn by iOS in its own grey. A keyboard cannot
  color it.
- There is no emoji or emoticon page: fcitx5-ios has none, and iOS has its own emoji keyboard.
- The toolbar is always open while nothing is typed, without Android's `>`.

## Building

On an Apple silicon Mac with Xcode 27 and pixi:

```sh
ios/build.sh <DATA_DIR> <WORK_DIR>
```

`<DATA_DIR>` is what `data/build.sh` wrote; the app is written to `<WORK_DIR>/out/plime-<VERSION>-ios.ipa`. The header
of `ios/build.sh` says what each step does and which environment variables it reads.

fcitx5-ios ba5f5a5, after its own `scripts/patch.sh`, is changed by `patches/0001-plime-keyboard.patch`
(`git apply`), the patches of fcitx5-rime, a submodule (`patches/0002-rime-release-sessions.patch` and
`patches/0003-rime-memory-page.patch`, `patch -p1`), the files of `overlay/`, copied over its sources, and the Chinese
texts of `strings.tsv`. Only its Rime keyboard is built in.

- **Rime data**: deployed while building, into `rime-data/build` beside the data, where librime looks for what the user
  directory lacks. The keyboard itself never deploys.
- **Names**: the app and the keyboard are PLIME, `io.github.lutianyu2001.plime`, and the keyboard opens the app with
  `plime://`, so that PLIME and Fcitx5 for iOS can be on the same phone.
- **Memory page**: `MemoryStats.swift` writes the keyboard's footprint, its peak and what iOS leaves it every two
  seconds into `memory/Rime.tsv`, started anew when it is over 1 MiB; `MemoryView.swift` shows it. Without an App Group
  the keyboard sends the three figures when it syncs.
- **Colors and shapes**: `overlay/uipanel/PlimeTheme.swift` has the skin's colors with their transparency, over iOS's
  own keyboard background, the keys' lower edge, and the labels; `ui.swift` takes its colors from it. In dark the
  symbols page has the navy of the skin's newer version, as on Android.
- **Sizes**: `height.swift` has the heights, 278 points in portrait (the strip of pinyin 22, the bar 41, the keys 215)
  and 204 in landscape; the symbols page is 255 and takes the bar's place. `ui.swift` has the gaps and font sizes.
- **Layout**: `overlay/fcitx5-keyboard-layouts/layout/qwerty.json` is the letters and the bottom row, in fcitx5-ios's
  own format with four additions: `subLabel.topLeft` (the small symbol), `subLabel.stacked` (， above 。), the key type
  `numpad`, and the action `symbol`, which puts its text in as it is, past Rime.
- **Number pad and symbols**: `PlimeNumpad.swift` and `PlimeSymbols.swift`. The symbols are
  `overlay/fcitx5-keyboard-layouts/symbol/plime.tsv`: category, symbol, and `full` where 全 is shown.
- **The pinyin**: `iosfrontend.cpp` leaves out the capability `Preedit`, so that fcitx5 gives the pinyin to the keyboard
  and not to the text field; `CandidateBar.swift` draws it with the caret at Rime's own position.
- **Keys** (`KeyModifier.swift`, `Key.swift`): the slide sends Rime one Left or Right a step. A symbol first has
  `plimeFinishComposition` select the highlighted candidate; pinyin after a moved caret is deleted before, since Rime
  would otherwise keep the candidate waiting for it. The 中/英 key turns Rime's Latin mode on and off, the first entry
  of fcitx5-rime's menu, since fcitx5-ios has no English input method to switch to; during a composition it sends End
  and Enter first.
- **Setting of the slide**: an option of `iosfrontend` (`iosfrontend.h`, `conf/iosfrontend.conf`), which tells the
  keyboard its value when it starts and whenever the app saves it; `ContentView.swift` shows it under 键盘.
- **User dictionary**: iOS ends a keyboard that it suspends with a file locked, and Rime locks its user dictionary as
  long as a session is open. `KeyboardViewController.swift` closes Rime's sessions two
  seconds after the last keyboard went away; they open again when one appears.
- **Switches**: `uipanel.cpp` passes the name of an action that has no icon, by which `PlimeTheme.swift` gives Rime's
  switches their names and states, where fcitx5-rime's text is "简 → 繁".

## Licences

fcitx5-ios is GPL-3.0, fcitx5-rime LGPL-2.1-or-later, librime and librime-lua BSD-3-Clause, Lua MIT, rime-ice GPL-3.0;
what is built from them is GPL-3.0, like PLIME.

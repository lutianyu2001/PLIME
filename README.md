<p align="center">
  <img src="./logo/PLIME.svg" alt="PLIME logo" width="240">
</p>

# PLIME

[![License](https://img.shields.io/badge/License-GPLv3-blue.svg)](https://www.gnu.org/licenses/gpl-3.0)
[![Release](https://img.shields.io/github/v/release/lutianyu2001/PLIME)](https://github.com/lutianyu2001/PLIME/releases/latest)

PLIME is a ready-to-use Chinese pinyin input method for Windows, macOS, Linux, Android and iOS. It is [PinyinLM](https://github.com/lutianyu2001/PinyinLM), a Transformer for whole-sentence pinyin input, set up in the [Rime](https://rime.im) engine with the [rime-ice](https://github.com/iDvel/rime-ice) dictionaries, and packed into one installer per system. It converts whole sentences offline, on your own device.

Demo video: <https://youtu.be/OVcHIDkd1wo>

## Table of Contents

- [Features](#features)
- [Download](#download)
- [Installation](#installation)
- [Models](#models)
- [Building from Source](#building-from-source)
- [Repo Structure](#repo-structure)
- [License](#license)

## Features

- **Reads the context**: the text already typed decides between homophones, such as 九瓶 (nine bottles) and 酒瓶 (wine bottles), both typed `jiuping`.
- **Offline**: PinyinLM runs on the device's own CPU, accesses no network and logs no keystrokes.
- **One package**: the engine, the dictionaries and the model are in a single installer.
- **Still Rime**: your user dictionary, your own `rime_ice.custom.yaml` and Rime's schemas keep working.

## Download

From the [latest release](https://github.com/lutianyu2001/PLIME/releases/latest):

| System | File | Requires | Frontend |
|---|---|---|---|
| Windows | [`plime-0.1.0-windows-x64.exe`](https://github.com/lutianyu2001/PLIME/releases/download/v0.1.0/plime-0.1.0-windows-x64.exe) | 64-bit Windows 8.1 or later | Weasel |
| macOS | [`plime-0.1.0-macos.pkg`](https://github.com/lutianyu2001/PLIME/releases/download/v0.1.0/plime-0.1.0-macos.pkg) | macOS 13.3 or later, Apple silicon or Intel | Fcitx5 for macOS |
| Linux | [`plime-0.1.0-linux.run`](https://github.com/lutianyu2001/PLIME/releases/download/v0.1.0/plime-0.1.0-linux.run) | Ubuntu 24.04, Debian 13, Fedora 41 or later, Arch Linux, or a distribution built on one of them | fcitx5-rime |
| Android | [`plime-0.1.0-android-arm64-standard.apk`](https://github.com/lutianyu2001/PLIME/releases/download/v0.1.0/plime-0.1.0-android-arm64-standard.apk) or [`-large.apk`](https://github.com/lutianyu2001/PLIME/releases/download/v0.1.0/plime-0.1.0-android-arm64-large.apk) | Android 6.0 or later, 64-bit ARM | fcitx5-android |
| iOS | [`plime-0.1.0-ios.ipa`](https://github.com/lutianyu2001/PLIME/releases/download/v0.1.0/plime-0.1.0-ios.ipa) | iOS or iPadOS 16.3 or later, and SideStore or AltStore | fcitx5-ios |

## Installation

### Windows

Needs 64-bit Windows 8.1 or later.

1. Download `plime-0.1.0-windows-x64.exe` and run it; allow it to make changes.
2. Pick a model and click Install. It takes about half a minute.
3. Press Win+Space to switch to 小狼毫 (Weasel) and type.

If `%APPDATA%\Rime` holds an older rime-ice or other files that would override PLIME's, the installer asks, then
moves them to `%APPDATA%\Rime.backup-<date>-<time>`; your user dictionaries and `*.custom.yaml` stay in use. To
switch the model, run the installer again. To uninstall, remove PLIME in Settings → Apps.

To update Weasel, run a newer PLIME installer; don't install Weasel on its own. Weasel's own installer replaces
PLIME's files in its folder, and PLIME then disappears from the schema list until you run PLIME's installer again.

### macOS

Needs macOS 13.3 or later, on Apple silicon or Intel.

1. Download `plime-0.1.0-macos.pkg` and open it.
2. On the Installation Type page, tick 大模型 (Large) for the Large model, or leave it for the Standard one; then
   click Install and enter your password. If macOS asks whether to allow “PLIME” to enable “小企鹅”, click Allow
   (twice).
3. Choose Fcitx5 in the input menu of the menu bar and type. Right after installing, it needs up to 20 seconds to
   get ready.

If `~/.local/share/fcitx5/rime` already has a Rime configuration that PLIME did not make, the installer moves it to
`~/.local/share/fcitx5/rime.backup-<date>-<time>`. To switch the model, run the installer again; your user
dictionaries and your own `rime_ice.custom.yaml` stay. The installer sets PLIME up for the user who runs it: another
user of the Mac runs it too (`macos/README.md` says why). To uninstall, run the commands in `macos/README.md`,
Uninstalling.

### Linux

Needs Ubuntu 24.04, Debian 13, Fedora 41 or later, Arch Linux, or a distribution built on one of them.

1. Download `plime-0.1.0-linux.run`.
2. In a terminal, run `sh plime-0.1.0-linux.run` as yourself, not with sudo. Choose a model, and enter your
   password when it asks. The Large model takes about a minute more: the installer compiles its plugin.
3. Log out and back in once. Press Ctrl+Space to switch to PLIME and type.

If `~/.local/share/fcitx5/rime` already has a Rime configuration that PLIME did not make, the installer moves it to
`~/.local/share/fcitx5/rime.backup-<date>-<time>`. To switch the model, run the installer again; your user
dictionaries stay. `--uninstall` puts the distribution's Lua plugin back; `linux/README.md` lists everything the
installer changes.

### Android

Needs Android 6.0 or later on a 64-bit ARM phone.

1. Download the APK of the model you want, `plime-0.1.0-android-arm64-standard.apk` or
   `plime-0.1.0-android-arm64-large.apk`, and open it to install it; allow installing from that source if Android
   asks.
2. Open PLIME, tap 启用输入法 and turn PLIME on, then tap 下一步, tap 选择输入法 and choose PLIME.
3. Tap a text field and type.

To switch the model, install the other APK over it; your user dictionaries stay. To uninstall, uninstall PLIME like
any other app.

### iOS

Needs an iPhone or iPad on iOS 16.3 or later.

1. Download `plime-0.1.0-ios.ipa` and install it with [SideStore](https://sidestore.io) or
   [AltStore](https://altstore.io), which signs it with your own Apple ID: PLIME's file is not signed, and iOS refuses
   it otherwise.
2. In Settings → General → Keyboard → Keyboards, tap Add New Keyboard… and choose PLIME.
3. Tap a text field, hold the globe key, choose PLIME and type.

A change of settings in the PLIME app reaches the keyboard once you tap 同步配置 there, which needs Allow Full Access:
`ios/README.md`, Changing settings. To uninstall, delete the app; your user dictionary goes with it.

## Models

The installer offers two models; iOS has the Standard one only, and Android has an APK for each.

- **Standard**: 4 layers, hidden size 384, with its character n-gram table (58.6 MB), on librime-lua with plain Lua
  (5.4; 5.5 on Arch Linux). It is the frontend's own plugin, except on Windows, where the installer puts librime
  1.18.0's official release in place of Weasel's older build. It is the model of the PinyinLM paper.
- **Large**: 12 layers, hidden size 512, without a table (22.1 MB), on a librime-lua plugin built against LuaJIT,
  which runs a model step about seven times faster than Lua 5.4.

## Building from Source

The models and the plugin come from [PinyinLM](https://github.com/lutianyu2001/PinyinLM), cloned beside this repository; rime-ice is cloned by the script. Build the Rime data first, then the installer of your system:

```bash
git clone https://github.com/lutianyu2001/PinyinLM
git clone https://github.com/lutianyu2001/PLIME
cd PLIME
data/build.sh build/data
```

Each system's README says what its installer needs and how to build it: [Windows](windows/README.md), [macOS](macos/README.md), [Linux](linux/README.md), [Android](android/README.md), [iOS](ios/README.md).

## Repo Structure

- `data/build.sh <OUT_DIR>`: the Rime data every installer copies into the frontend's shared data directory (or its
  user directory, where it has no shared one an installer may write), and the two models. PLIME's own configuration
  is `plime.yaml`, which rime-ice's schema takes with a patch, so that a user's own `rime_ice.custom.yaml` still
  applies on top, and PLIME's processors in `data/lua/`: `plime_save_options.lua` saves a switch however it is
  turned, and `plime_script_text.lua` makes Control+Return commit the pinyin without the spaces between its
  syllables. The header of `data/build.sh` says what it writes and where the sources come from.
- `themes/`: the themes and where each comes from (`themes/README.md`).
- `windows/`, `macos/`, `linux/`, `android/`, `ios/`: each system's installer.
- `tests/same.sh <OUT_DIR>`: checks that the Rime data is what PinyinLM's evaluation setup (`setup_user.sh`) makes
  at the same PinyinLM commit, apart from where the patch is, the schema's name and its switches.
- `tests/smoke.sh <OUT_DIR> <standard|large> <DRIVER> [shared]`: types a few inputs into a headless Rime set up with
  the Rime data and one model, in the user directory or (with `shared`) the shared data directory, and checks the
  first candidates, the deployed schema, and that a switch turned by a key binding is saved for the next session.
  `tests/shared-driver.sh` builds a driver for the shared mode.

## License

GPL-3.0, since the package includes rime-ice (GPL-3.0). PinyinLM's own code and models are Apache-2.0.

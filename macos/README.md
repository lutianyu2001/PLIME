# PLIME for macOS

`plime-<VERSION>-macos.pkg` installs Fcitx5 for macOS with its Rime plugin, rime-ice with PinyinLM and the chosen
model, and the Windows 11 theme, for the user logged in at the Mac. It runs on macOS 13.3 or later, on Apple silicon
and Intel Macs.

## Installing

1. Open `plime-<VERSION>-macos.pkg`. It is signed and notarized, so macOS opens it straight from a download.
2. On the Installation Type page, tick Large for the Large model, or leave it for the Standard one, then install (it
   asks for an administrator's password).
   From macOS 15, macOS then asks twice whether to allow “PLIME” to enable “小企鹅” (Fcitx5): click Allow both
   times.
3. Choose Fcitx5 in the input menu of the menu bar and type pinyin: PinyinLM's sentence is the first candidate.
   Right after installing, Rime needs up to 20 seconds to prepare rime-ice.

Installing again (for the other model, or a newer package) keeps the user's own Rime files (user dictionaries,
sync, a `rime_ice.custom.yaml` of their own, which applies on top of PLIME's `plime.yaml`). A Rime user directory
that PLIME did not make is moved to `~/.local/share/fcitx5/rime.backup-<time>`, and a Fcitx5 profile without Rime
to `~/.config/fcitx5/profile.backup-<time>`.

## What it installs

Everything the package carries goes to `/Library/Application Support/PLIME`; `setup.sh` (run by the package for the
chosen model) puts it in place as Fcitx5 for macOS's own installer would:

| Where | What |
|---|---|
| `/Library/Input Methods/Fcitx5.app` | Fcitx5 for macOS, for this Mac's architecture and with the menu bar icon of its macOS version, signed with PLIME's Developer ID |
| `~/Library/fcitx5` | the Rime plugin (`lib/fcitx5/librime.so`, `plugin/rime.json`) and its shared data (`share/`) |
| `~/.local/share/fcitx5/rime` | the Rime user directory: rime-ice with PinyinLM, the model as `pinyinlm.safetensors`, `.plime` (the model and when it was installed) |
| `~/.config/fcitx5` | `profile` (Rime as the input method), `config` (active by default), `conf/webpanel.conf` (the theme) |
| `~/.local/share/fcitx5/theme/win11.conf` | the Windows 11 theme in the candidate panel's theme list |

Fcitx5 is then registered and enabled as an input source, and started (stopped first if it was running), so Rime
prepares rime-ice while the installer shows its last page.

### Only the user who installs, and the user directory

The package sets PLIME up for the user logged in at the Mac. Another user of the Mac runs the package once
themselves, and so does a user created later. Fcitx5 for macOS keeps its plugins in each user's
`~/Library/fcitx5`, so that user has no Rime plugin until then either. There are two other ways, and PLIME takes
neither:

- `/Library/User Template`, macOS's template for new users' homes, is protected by System Integrity Protection
  (`/System/Library/Sandbox/rootless.conf`), so an installer cannot write there.
- A login item in `/Library/LaunchAgents` would set up each user at login, but it would run at every login of every
  user for the sake of the rare new account.

The Rime data goes into the Rime user directory, not Rime's shared data directory. Fcitx5 for macOS's shared
directory is `~/Library/fcitx5/share/rime-data`, which belongs to its Rime plugin: Fcitx5's
[documentation](https://fcitx-contrib.github.io/docs/im/rime) says not to change anything under `~/Library/fcitx5`,
and the plugin's update writes its own `default.yaml` there, the name of a file rime-ice ships. The user directory
is where Fcitx5 for macOS and rime-ice both say a schema goes. PLIME's configuration is `plime.yaml`, which
rime-ice's schema takes with a patch, so the user directory stays free for the user's own `rime_ice.custom.yaml`.

## Uninstalling

Remove Fcitx5 from the input sources (System Settings > Keyboard > Input Sources, Edit), then run in Terminal:

```sh
killall Fcitx5
sudo rm -rf "/Library/Input Methods/Fcitx5.app" "/Library/Application Support/PLIME"
rm -rf ~/Library/fcitx5 ~/.config/fcitx5 ~/.local/share/fcitx5/theme/win11.conf
for p in core standard large; do sudo pkgutil --forget org.plime.pkg.$p; done
```

This keeps the Rime user directory, `~/.local/share/fcitx5/rime`, with the user dictionaries; delete it as well to
remove everything.

## Versions

| Part | Version | Source |
|---|---|---|
| Fcitx5 for macOS | 0.4.2, the newest release (fcitx5 5.1.23) | [fcitx-contrib/fcitx5-macos](https://github.com/fcitx-contrib/fcitx5-macos/releases/tag/0.4.2) |
| Rime plugin | fcitx5-plugins `macos-0.4.2` (fcitx5-rime 4e99631) | [fcitx-contrib/fcitx5-plugins](https://github.com/fcitx-contrib/fcitx5-plugins) |
| librime | 7bc3fb0 (1.17.0 and 66 commits), with librime-lua, librime-octagram, librime-predict and librime-qjs merged in | [fcitx-contrib/fcitx5-prebuilder](https://github.com/fcitx-contrib/fcitx5-prebuilder) b52986a |
| librime-lua | 6da5d6c | the same |
| Lua (Standard) | 5.4.8, in the stock plugin | the same |
| LuaJIT (Large) | v2.1 at b82d612 (2026-11-28), static | [LuaJIT/LuaJIT](https://github.com/LuaJIT/LuaJIT) |

`versions.sh` pins each download by its SHA-256.

## Fcitx5 for macOS's layout

- The release holds `Fcitx5-<arch>.tar.bz2` (the app), `Fcitx5-<arch>-dev.tar.bz2` (headers and CMake files) and
  an installer app whose `install.sh` unpacks the app into `/Library/Input Methods`, picks the menu-bar icon for the
  macOS version (`menu_icon_26.pdf` from macOS 26), removes the quarantine flag, signs the app ad hoc, unpacks the
  chosen plugins into `~/Library/fcitx5`, copies its default config if there is none, and registers and enables the
  input source (`register_im` as root, `enable_im` as the user). `im/` holds our own two small programs for that
  last step; ours also enables the Simplified Chinese mode, and is installed as `PLIME`, the name macOS shows when it
  asks the user to allow it.
- A plugin is `<name>-<arch>.tar.bz2` plus `<name>-any.tar.bz2` from fcitx5-plugins' release of the same tag. The
  Rime plugin links librime and its plugins statically, so one file, `lib/fcitx5/librime.so`, holds all of them.
- The input source's id is `org.fcitx.inputmethod.Fcitx5`, as is the bundle id. Under it are three modes, `.fcitx5`,
  `.zhHans` and `.zhHant`; the input menu offers Fcitx5 once the source and one mode are enabled.

## The Large model's engine

The Large model needs librime-lua on LuaJIT. `engine/build.sh <arm64|x86_64> <WORK_DIR>` (run through
`engine/pixi.toml`) builds the Rime plugin as fcitx5-prebuilder and fcitx5-plugins build the stock one, with the same
sources, patches and prebuilt dependencies, but with LuaJIT in place of Lua 5.4: LuaJIT is built static
(`make amalg BUILDMODE=static`, deployment target 13.3) and its library and headers take Lua's place, so librime-lua
links it unchanged. It writes `rime-jit-<arch>.tar.bz2`, the stock plugin tarball with that `librime.so`. Every
plugin in the package targets macOS 13.3, as Fcitx5 for macOS does.

## Building

On a Mac with Xcode (or its command line tools) and pixi:

```sh
data/build.sh <DATA_DIR>
macos/build.sh <DATA_DIR> <WORK_DIR>
```

`macos/build.sh` downloads and checks the pinned files into `<WORK_DIR>/cache`, builds the LuaJIT engines for both
architectures when they are missing (about half a minute each on an M5 Max), signs what it ships, and writes
`<WORK_DIR>/out/plime-<VERSION>-macos.pkg`. `PLIME_VERSION` sets the version. Three more variables sign the release
package (Signing and Gatekeeper, below):

```sh
SIGN_APP="Developer ID Application: <NAME> (<TEAM_ID>)" SIGN_PKG="Developer ID Installer: <NAME> (<TEAM_ID>)" \
  NOTARY_PROFILE=<PROFILE> macos/build.sh <DATA_DIR> <WORK_DIR>
```

Without them the build still works: the programs are signed ad hoc and the package is unsigned.

The package is three components: `core.pkg` puts everything under `/Library/Application Support/PLIME`, and
`standard.pkg` and `large.pkg`, which carry no files, run `setup.sh standard` or `setup.sh large`. The installer's
Installation Type page lists both models: Large is a checkbox, and Standard, which cannot be clicked, is ticked
whenever Large is not (`pkg/distribution.xml`), in English or Simplified Chinese (`pkg/resources/`).

## Signing and Gatekeeper

The release package is signed with a Developer ID Installer certificate, notarized by Apple and stapled, so a copy
downloaded with the quarantine flag opens and installs with no Gatekeeper prompt (`spctl -a -vv -t install <PKG>`:
accepted, source=Notarized Developer ID). `sign.sh`, which `build.sh` sources, does the signing:

- With `SIGN_APP` (a Developer ID Application identity in the keychain), every Mach-O file in Fcitx5.app and in the
  Rime plugins (the stock one and the LuaJIT one, for both architectures) is signed inside out with the hardened
  runtime and a secure timestamp, and so are `bin/PLIME` and `bin/register_im`. The tarballs are packed again with
  the signed files.
- Fcitx5.app is signed with `fcitx5.entitlements`, three exceptions from the hardened runtime:
  - `allow-jit`, for the Large model's LuaJIT on Apple silicon and for JavaScriptCore;
  - `allow-unsigned-executable-memory`, for LuaJIT on Intel;
  - `disable-library-validation`, for the plugins Fcitx5's own plugin manager installs, which are signed ad hoc.
  They are declared from what the code does, and tested only on Macs with System Integrity Protection off.
- The menu bar icon is inside the app's seal, so the app is signed twice, once with each icon
  (`Fcitx5-<arch>-menu15.tar.bz2`, `Fcitx5-<arch>-menu26.tar.bz2`). `setup.sh` unpacks the one for the macOS version
  and changes nothing in the app.
- With `SIGN_PKG` (a Developer ID Installer identity), `productbuild` signs the package. With `NOTARY_PROFILE`,
  `notarytool` submits it and waits, and `stapler` staples the ticket to it; when Apple refuses it, Apple's log is
  printed.

Apple's notary service does not look inside the `.tar.bz2` files, so its acceptance of the package covers the package
and `bin/` only. Fcitx5.app and the plugins pass notarization too when submitted on their own, as a zip. Installing
does not depend on it: `setup.sh` unpacks them without the quarantine flag.

To set up a Mac to sign (an Apple Developer Program membership; only the account holder can create Developer ID
certificates):

1. Create a Developer ID Application and a Developer ID Installer certificate at
   https://developer.apple.com/account/resources/certificates/add, and import each with its private key into the
   login keychain (`security import <P12> -k ~/Library/Keychains/login.keychain-db`).
2. Create a team API key at https://appstoreconnect.apple.com/access/integrations/api, and store it for notarytool:
   `xcrun notarytool store-credentials <PROFILE> --key <P8> --key-id <KEY_ID> --issuer <ISSUER_ID>`.
3. Over ssh, unlock the login keychain in the same session before building
   (`security unlock-keychain ~/Library/Keychains/login.keychain-db`); otherwise `codesign` fails with
   `errSecInternalComponent`.

Apple's check of a submission takes from about a minute to half an hour.

## Testing

`test/time.sh <RIME_LM_FILES> <OUT_DIR> [LOADMAX]` times both engines as the PinyinLM paper times its Mac runs:
PinyinLM's headless driver types the first 100 web test cases (`macs/test100-e20.tsv`) one key at a time in one
process, two rounds, and records each key's time. The driver loads the plugin's own `librime.so` through
`test/shim.c`, so it times the code the package installs; `SHARE=<DIR>` reads the package's files from an expanded
package instead of an installed one. Its header says what it needs.

Package 0.1.0, PinyinLM bb27bde, 2026-12-11 (ms; keys from the 5th of each input, 2265 keys; the two rounds' p99
agree within 0.4 ms, round 1 shown; none over 100 ms):

| Mac | Model | mean | p95 | p99 | max | first key of a case: mean / max | first candidates right |
|---|---|---|---|---|---|---|---|
| Mac Studio, M5 Max, macOS 27.2.1 | Standard | 13.7 | 22.0 | 24.5 | 27.9 | 37.0 / 43.9 | 79 of 100 |
| | Large | 15.2 | 24.8 | 27.8 | 31.6 | 46.8 / 56.3 | 82 of 100 |
| Mac mini 2018, i7-8700B, macOS 15.8.3 | Standard | 34.1 | 58.4 | 67.0 | 77.1 | 87.2 / 106.5 | 79 of 100 |
| | Large | 29.3 | 53.6 | 63.9 | 74.2 | 76.6 / 99.6 | 82 of 100 |

- Both models stay within the 100 ms budget on both Macs, so the package offers both on Apple silicon and Intel.
- A run started below a 1-minute load of 4.5 on the Mac Studio (a stuck system service, CursorUIViewService, kept
  one core busy, so its load stayed near 3.5) and 3 on the mini, and counted when the load stayed below 1.5 times
  that.
- The Standard model's first candidates equal PinyinLM's Mac Studio run of the same model on librime 1.18.0
  (`macs/out118-e20-mws/out-cap4-1`) in 98 of 100 cases, with 79 right in both; its p99 there was 25.8 ms.
- Rime's first deployment of rime-ice (the driver on a fresh user directory) takes 16.7 to 17.4 s on the mini and
  about 7 s on the Mac Studio. The package starts Fcitx5 at the end of the installation, so this happens while the
  installer shows its last page.

On the Mac Studio, after installing the package with the Large model, typing `nihao`, `ngshide`, `woxiangchifanle`
and `jintiantianqizhenhao` in TextEdit with space after each gives 你好, 嗯是的, 我想吃饭了 and 今天天气真好.

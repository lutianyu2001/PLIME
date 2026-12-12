# PLIME for Windows

One installer, `plime-<VERSION>-windows-x64.exe`, that installs Weasel (小狼毫), puts rime-ice with PinyinLM, the
chosen model and the Windows 11 theme into Weasel's shared data directory, and deploys. The Rime user directory
(`%APPDATA%\Rime`) keeps only what is the user's own. How a user installs it is in the top-level `README.md`.

## Building

```sh
windows/build.sh <OUT_DIR>
```

It runs on Linux and writes `<OUT_DIR>/plime-<VERSION>-windows-x64.exe` (about 89 MB). makensis (NSIS 3.13) and
7-Zip come from this directory's pixi environment (`pixi.toml`). Its header lists what goes in and the environment
variables; the Rime data is `data/build.sh`'s output, used unchanged. Downloads are kept in `build/cache/windows/`
and checked against the SHA-256 hashes in the script.

## What the installer does

`installer.nsi`, in order:

1. Shows one page: the model, Standard (the default, or the model installed last) or Large.
2. Stops a running Weasel server. Rime reads a file in the user directory before the shared one of the same name,
   so whatever in `%APPDATA%\Rime` bears the name of one of PLIME's files or folders (an older rime-ice, a
   `lua\`, a `pinyinlm.safetensors`), and a `default.custom.yaml` whose `schema_list` leaves out `rime_ice`,
   would override PLIME's. The installer asks, then moves these into `%APPDATA%\Rime.backup-<YYYYMMDD-HHMMSS>`;
   the user's own files stay (`custom_phrase.txt`, `*.custom.yaml`, user dictionaries, `build\`). A
   `rime_ice.custom.yaml` or `weasel.custom.yaml` that an earlier PLIME wrote there is deleted.
3. Runs Weasel 0.17.4's own installer silently (`/S`): it installs Weasel, registers the input method for
   Simplified Chinese and starts the server.
4. Stops the server and replaces Weasel's `rime.dll` with the engine for the chosen model (below).
5. Copies `data/build.sh`'s `rime/`, the model as `pinyinlm.safetensors` and `themes/weasel/plime_weasel.yaml` into
   Weasel's shared data directory (`C:\Program Files\Rime\weasel-0.17.4\data`), after removing an earlier PLIME's
   copy there. rime-ice's `weasel.yaml` takes the theme with `__patch: [plime_weasel:/patch, weasel.custom:/patch?]`
   (`build.sh` adds it), and `rime_ice.schema.yaml` takes `plime.yaml` the same way, so that the user's
   `weasel.custom.yaml` (which Weasel's settings write) and `rime_ice.custom.yaml` apply on top of PLIME's. It
   records the model in `HKCU\Software\PLIME` and writes PLIME's uninstaller.
   Once for each user directory, it also takes `var/option/emoji` out of `%APPDATA%\Rime\user.yaml`: rime-ice
   turned emoji candidates on at every start, while PLIME starts with them off and keeps the user's own choice
   after that. The file `.plime-emoji` there marks that it was done, so a later install keeps a choice made since.
6. Deploys (`WeaselDeployer.exe /deploy`) and starts the server.

A run takes 20–40 seconds. It needs 64-bit Windows 8.1 or later and administrator rights (Weasel's installer
does). It writes a log to `%TEMP%\plime-install.log`. Silent install: `/S`, with `/MODEL=standard` (the default)
or `/MODEL=large`. Running it again switches the model: `rime.dll` and `pinyinlm.safetensors` change, and the
plugin's kernel cache of the model before (`%APPDATA%\Rime\pinyinlm.safetensors.cache`) is deleted.

Weasel's own installer, run on its own over PLIME, writes its `default.yaml` and `weasel.yaml` over rime-ice's in
the shared data directory and its `rime.dll` over PLIME's: PLIME leaves the schema list and the theme goes, until
PLIME's installer runs again. Weasel's update check stays off (a silent install sets `CheckForUpdates` to 0), so
this happens only when someone installs Weasel by hand; the top-level `README.md` tells users not to.

Settings → Apps lists PLIME alone (Weasel's own entry is hidden). Its uninstaller (`plime-uninstall.exe` in
Weasel's folder; `/S` for a silent one) removes PLIME's data from the shared data directory, then runs Weasel's
uninstaller, which removes only the files at the top of `data\` and so would leave PLIME's folders behind. The user
directory stays, as Weasel leaves it.

## The engines

| Model | `rime.dll` | Lua |
|---|---|---|
| Standard | librime 1.18.0's own Clang x64 release (`rime-1.18.0-Windows-clang-x64.7z`) | 5.4.9, in librime-lua's tree |
| Large | built by `.github/workflows/windows-librime-luajit.yml` | LuaJIT 2.1.1795877850 (commit b82d612) |

Both carry librime-lua 6da5d6c, librime-octagram 57d18b9 and librime-predict 920bd41, merged into `rime.dll`, as
librime 1.18.0's Windows releases do.

- **Weasel's newest release** is 0.17.4 (2025-06-04). It ships librime 1.13.1 built with MSVC, with librime-lua on
  Lua 5.4. Its nightly build (0.17.4.101, 2026-11-28) ships librime 1.18.0, also MSVC. PLIME takes the release and
  replaces its `rime.dll`, as Weasel's own `get-rime.ps1 -use weasel` does to update librime. The engine is then the
  one the PinyinLM paper measured (librime 1.18.0), and Clang's build, not MSVC's: the user decided on 2026-12-02
  that the product does not run on the MSVC build, whose Lua ran the model 2.5 times slower in PinyinLM's
  measurements on Windows (PinyinLM `experiments/scratch-c2b6707c/v29/win/README.md`).
- **The LuaJIT build** follows librime's own `windows-build.yml` for Clang on x64 (Visual Studio's bundled Clang,
  Ninja, librime's `build.bat`), with two changes: LuaJIT is built first with its `msvcbuild.bat static` (the
  static C runtime, as librime links it), and librime-lua is given LuaJIT's `lua51.lib` and headers through the
  environment (`librime/librime-lua-luajit.patch`: librime-lua otherwise looks for Lua through pkg-config, which
  Windows lacks, or builds its in-tree Lua 5.4). The workflow checks that `rime.dll` carries LuaJIT and not Lua 5.4,
  and uploads it with its `version-info.txt` as the artifact `librime-luajit-windows-x64`; `build.sh` downloads the
  newest successful run's. The plugin loads `charmodel_jit.lua` by itself under LuaJIT.

## Tested on izep

izep (ASUS ROG Zephyrus G15, Ryzen 9 6900HX, 7.3 GB, Windows 10 19045), 2026-12-11, with PinyinLM 1378ee5d's data:

- Installs through the installer's pages (`test/ui-demo.ps1`), 20–24 s each. Over an earlier PLIME that had put
  rime-ice into `%APPDATA%\Rime`, it asked, moved 28 entries into the backup and deleted that PLIME's
  `rime_ice.custom.yaml` and `weasel.custom.yaml`; the user dictionary and `custom_phrase.txt` stayed. The deployed
  schema has the sentence maker once and the name PLIME, and Rime's schema menu (F4) lists PLIME.
- With a `rime_ice.custom.yaml` (`menu/page_size: 7`) and a `weasel.custom.yaml` (`style/color_scheme: aqua`) of
  the user's, a deploy keeps the sentence maker and takes both.
- A silent switch to the Large model: Weasel's `rime.dll` and the shared `pinyinlm.safetensors` are the expected
  files (by SHA-256), the kernel cache of the Standard model is gone.
- Typed into Notepad through Weasel (`test/type-demo.ps1`): `nihao`, `ngshide`, `woxiangchifanle`,
  `jintiantianqizhenhao`, `woxianghepengyouyiqiquchifan` give 你好, 嗯是的, 我想吃饭了, 今天天气真好 and
  我想和朋友一起去吃饭 as the first candidate with either model (rime-ice alone gives 我想喝朋友一起去吃饭 for
  the last), in the Windows 11 theme (dark, following Windows).
- Built from PLIME 82d6214 and cd2d255's data: the schema menu (F4) shows the switches with PLIME Web's symbols
  (文 / 。 / 简 / 😑 / 🌙 folded, 文 → A and so on unfolded), emoji candidates start off, and a `user.yaml` with
  `emoji: true` saved loses that line on the first install and keeps it on the next; its other options stay. Weasel
  shows a switch only by its states (librime's switcher gives a switch candidate no other text), so the switches'
  names in PLIME Web (中英文切换 and the rest) have no place there.
- Built from PLIME 4a74e1b's data (`test/type-demo.ps1 -Toggle ^+4`): Ctrl+Shift+4 turns 简 to 繁 at once
  (`user.yaml` gets `traditionalization: true` before Weasel's server stops), and after the server is stopped and
  started again guojia and woxianghepengyouyiqiquchifan still come out as 國家 and 我想和朋友一起去喫飯;
  Ctrl+Shift+4 again gives 国家 and 你好, and `traditionalization: false`.
- Built from PLIME 88b9ec2's data (`test/type-demo.ps1 -Commit ENTER`, `CTRL-ENTER`, `SHIFT`): meizuodao shows
  `mei zuo dao` while it is typed, and Return, Ctrl+Return and Shift each put `meizuodao` into Notepad, without the
  spaces; after Shift (English letters) a second Shift goes back, and nihao and the sentence come out as before.
- PLIME's uninstaller (`/S`) leaves no `C:\Program Files\Rime\weasel-0.17.4`, no uninstall entries and no
  `HKCU\Software\PLIME`; `%APPDATA%\Rime` stays. A fresh install after it asked nothing.

Screenshots of the pages, the schema menu and the typed text are in `test/results/izep-2026-12-11/screens/`.

Per-key time, the paper's way on Windows (`test/time-win.sh`): the first 100 web test cases key by key through
PinyinLM's timing driver, not throttled, on logical processor 12, keys from the fifth; ms:

| model | round | keys | mean | p50 | p95 | p99 | max | keys over 100 ms |
|---|---|---|---|---|---|---|---|---|
| Standard | 1 | 2265 | 34.2 | 35.4 | 56.9 | 67.2 | 659.9 | 5 (0.22%) |
| Standard | 2 | 2265 | 33.6 | 35.0 | 55.9 | 62.9 | 648.6 | 1 (0.04%) |
| Large | 1 | 2265 | 23.5 | 22.6 | 44.0 | 56.4 | 87.4 | 0 |
| Large | 2 | 2265 | 23.9 | 22.6 | 44.6 | 59.6 | 86.1 | 0 |

Both models stay within PinyinLM's limit, p99 of at most 100 ms a key, on this laptop. Each round of the Standard
model has one key near 650 ms, at a different key each time (PinyinLM's run of the same engine there in December
2026 had one of 679.7 ms). The two rounds give the same first candidate in 100 of 100 cases for each model. Run
2026-12-11 10:52–11:00 on izep's clock with the machine's CPU use at 1–11%, `data/build.sh`'s data at PinyinLM
bb27bde (its plugin differs from f633a9d's only in how it reads the user's word list when it starts). The raw
times, first candidates and run log are in `test/results/izep-2026-12-11/`; `test/stats.py` makes the table.

## Testing on a Windows machine

- `test/desktop-run.sh <HOST> <PROGRAM> ['<ARGUMENTS>']` (the arguments as one word): runs a program over ssh but
  in the logged-in desktop session (a scheduled task), elevated unless `RUNLEVEL=Limited`, and waits for it. An
  installer run over ssh alone would start Weasel's server in the ssh session, where no application reaches it.
- `test/type-demo.ps1`: makes Weasel the active input method (through TSF, as Win+Space does), types inputs into
  Notepad and takes screenshots; it gives up when the keyboard or mouse was used in the last minute. Run it with
  `RUNLEVEL=Limited`: Windows' default-input-method override does not switch an input method already in use.
- `test/ui-demo.ps1 -Installer <EXE> [-Confirm]`: runs the installer through its pages with the keyboard, taking a
  screenshot of each, the default model chosen; `-Confirm` when it is to ask before a backup. Run it elevated (the
  default of `desktop-run.sh`), so that its keys reach the installer without a UAC prompt.
- `test/time-win.sh`: the timing above; it needs PinyinLM's Windows setup (`~/rime-118`) on the machine.

## Licences and sources

The installer redistributes Weasel 0.17.4 (GPL-3.0; source: <https://github.com/rime/weasel/tree/0.17.4>), librime
1.18.0 (BSD-3-Clause; <https://github.com/rime/librime/tree/1.18.0>) with librime-lua
(<https://github.com/hchunhui/librime-lua/tree/6da5d6cedb853380ed1b5b9b6979cb1a9c028353>, BSD-3-Clause),
librime-octagram (<https://github.com/lotem/librime-octagram/tree/57d18b9f58e5284bd891d559f6bdd16cf60341e9>,
BSD-3-Clause) and librime-predict (<https://github.com/rime/librime-predict/tree/920bd41ebf6f9bf6855d14fbe80212e54e749791>,
BSD-3-Clause), and LuaJIT (MIT; <https://github.com/LuaJIT/LuaJIT/tree/b82d612fe6d4d9901e63cb9fb9d7ddd201b03180>).

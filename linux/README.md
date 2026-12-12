# PLIME for Linux

One file, `plime-<VERSION>-linux.run`, installs everything: fcitx5 and fcitx5-rime from the distribution, rime-ice with
PinyinLM and the chosen model, and the Windows 11 theme, and makes fcitx5 the input method.

## Installing

Run it as yourself (not with sudo) in a terminal:

```sh
sh plime-<VERSION>-linux.run
```

It asks which model to use and asks for your password when it installs packages. Opened from a file manager, it
opens a terminal for that. When it is done, log out and back in once; then Ctrl+Space switches to PLIME.

- **Standard** (58.6 MB): 4 layers with an n-gram table, the paper's model, on the distribution's own Lua plugin.
- **Large** (22.1 MB): 12 layers, no n-gram table. It needs a librime-lua built against LuaJIT, which the
  installer compiles on your machine (about a minute; it installs a compiler and librime's headers for it) and puts
  in place of the distribution's.

Options: `--model standard|large` skips the question, `--yes` asks nothing (Standard unless `--model` says
otherwise), `--uninstall` puts the distribution's Lua plugin back. Running it again with the other model switches
models; the Rime user directory keeps your user dictionaries.

Every user of the machine gets PLIME: users created later have it from `/etc/skel`, and each run of the installer
brings the other users who already have PLIME up to date, each keeping their own model. The LuaJIT plugin is one for
the whole machine and stays while any user has Large. Emoji candidates start off; a switch turned from the tray menu
or from Rime's own menu (Ctrl+\` or F4) stays as it was turned after a restart.

What it changes:

- packages: `fcitx5`, `fcitx5-rime` and the Lua plugin, the GTK and Qt modules and the configuration tool, from
  the distribution;
- `~/.local/share/fcitx5/rime/`: rime-ice with PinyinLM, `pinyinlm.safetensors` (the chosen model). A Rime
  directory that PLIME did not make is moved aside first, to `rime.backup-<date>-<time>`. The first run of this
  version takes the emoji state that rime-ice saved out of `user.yaml`, once, so emoji candidates start off;
- `~/.local/share/fcitx5/themes/win11-light`, `win11-dark`, and in `~/.config/fcitx5/conf/classicui.conf` the
  light theme, with the dark one when the desktop is dark;
- `~/.config/fcitx5/profile`: Rime added to the input methods;
- the input method of the desktop: `im-config -n fcitx5` on Debian and Ubuntu, `fcitx5-autostart` on Fedora,
  `~/.config/environment.d/90-plime-fcitx5.conf` on Arch, and on KDE Plasma the virtual keyboard setting of KWin;
- with Large: `/usr/local/lib/plime/` (the plugin's source, build script and build), the distribution's
  `librime-lua.so` replaced by ours, and a hook of the package manager (`/etc/apt/apt.conf.d/80plime`,
  `/etc/dnf/libdnf5-plugins/actions.d/plime.actions`, `/etc/pacman.d/hooks/plime.hook`) that puts ours back after an
  update of librime or its Lua plugin, rebuilt when librime itself changed;
- `/etc/skel/.local/share/fcitx5/`, `/etc/skel/.config/fcitx5/` and the input method files above in `/etc/skel`, for
  users created later, and the same files in the home of every other user who has PLIME. `--uninstall` removes the
  `/etc/skel` copies.

## Supported systems

PLIME needs librime 1.10 or newer: Ubuntu 24.04, Debian 13, Fedora 41 and later, Arch, and the distributions built
on them. On older ones (Ubuntu 22.04 with librime 1.7.3, Debian 12 with 1.8.5) the Lua plugin lacks what PinyinLM
uses, and the installer stops before changing anything.

Tested in containers (`test/container.sh`), with the versions the distributions had on 2026-12-11:

| Distribution | librime | Lua plugin | LuaJIT | fcitx5, fcitx5-rime | Standard | Large |
|---|---|---|---|---|---|---|
| Ubuntu 24.04 | 1.10.0 | librime-plugin-lua 1.10.0+dfsg1~git20230917, Lua 5.4 | 2.1.0+git20231223 | 5.1.7, 5.1.4 | agrees 100/100 | agrees 99/100 |
| Debian 13 | 1.13.1 | librime-plugin-lua 1.13.1+dfsg1~git20241221, Lua 5.4 | 2.1.0+openresty20250117 | 5.1.12, 5.1.10 | agrees 100/100 | agrees 99/100 |
| Fedora 44 | 1.16.1 | librime-lua 1.16.1, Lua 5.4 | 2.1.1767980792 | 5.1.23, 5.1.15 | agrees 100/100 | agrees 100/100 |
| Arch | 1.18.0 | in the librime package, Lua 5.5.1 | 2.1.1795877850 | 5.1.25, 5.1.17 | agrees 100/100 | agrees 100/100 |

"Agrees" counts the first candidates of the 100 web test cases of PinyinLM's timing runs (`v11/test100.tsv`), typed
without their contexts, that equal those of PinyinLM's own driver on librime 1.18.0 (Lua 5.4 for Standard, LuaJIT for
Large) with the same data and model. The one that differs on Ubuntu and Debian, kuaijiandila with Large (快减低啦 against
快见底啦), comes with that librime, not with the plugin. `tests/smoke.sh` and the Control+Return check pass on all eight. On
Ubuntu 24.04 with Large, the installer run inside an X session (`test/desktop.sh`) switched the input method and started
fcitx5 itself; typed into a GTK 4 text field, woxiangchifanle, jintiantianqizhenhao and quguangzhouwanba came out as
我想吃饭了, 今天天气真好 and 去广州玩吧, each PinyinLM's first candidate in the Windows 11 light theme. `test/hook.sh` passes on all
four: the package manager's hook puts the LuaJIT plugin back after a reinstall of the distribution's, and switching to
Standard or `--uninstall` restores the distribution's plugin and removes the hook. `test/users.sh` passes on all four,
and `test/tray.sh` on Ubuntu 24.04 (fcitx5-rime 5.1.4) and Arch (5.1.17).

## The LuaJIT plugin

librime loads plugins only from its own directory (`<libdir>/rime-plugins`), and librime-lua uses librime's C++
internals, so the plugin must be built for the very librime installed and must take the place of the
distribution's. `payload/plugin/build.sh` compiles librime-lua at commit 6da5d6c (the one Arch builds librime
1.18.0 with) against the system's librime and LuaJIT, with librime's own headers where the distribution ships them
(Debian, Ubuntu) and those of librime's release of the installed version otherwise (Fedora and Arch install only
the C API's). `payload/plugin/sync.sh` puts it in place and keeps it there: it records the checksum of the
`librime.so.1` it was built for and rebuilds when that changes.

Building on the user's machine was chosen over a build per release: Arch updates librime as it comes, Fedora
within a release, and a plugin built for another librime crashes the frontend.

## Per-key time

`test/timing.sh` types the same 100 cases key by key, each with its context as the PinyinLM paper times them, with
PinyinLM's headless driver in a container set up by the installer, pinned to core 6 of an AMD Ryzen 9 5950X once its two
hardware threads (CPUs 6 and 22) have been at least 95% idle and the other CPUs that share its L3 cache (0-7 and 16-23)
at least 90%; a run after which they were less idle than that is repeated. `test/timestats.sh` summarizes the runs: ms a
key, without each case's first key (as the PinyinLM paper reports it), against a budget of 100 ms at p99. The first
run is an anchor: the paper's own setup, whose record `test/timestats.sh` checks before it prints anything.

| Run | Model | Lua | mean | p50 | p99 | max |
|---|---|---|---|---|---|---|
| The paper's setup on this machine's librime 1.10.0 (anchor) | Standard | Lua 5.4 | 34.65 | 35.94 | 62.13 | 72.39 |
| This machine's librime 1.10.0, PLIME's data | Standard | Lua 5.4 | 33.86 | 35.65 | 58.73 | 68.97 |
| Ubuntu 24.04 | Standard | Lua 5.4 | 32.91 | 34.44 | 57.33 | 67.89 |
| Debian 13 | Standard | Lua 5.4 | 38.92 | 41.68 | 65.52 | 72.97 |
| Fedora 44 | Standard | Lua 5.4 | 40.59 | 43.23 | 69.61 | 78.31 |
| Arch | Standard | Lua 5.5.1 | 32.11 | 34.40 | 60.11 | 70.19 |
| Ubuntu 24.04 | Large | LuaJIT | 20.35 | 20.20 | 43.37 | 48.98 |
| Debian 13 | Large | LuaJIT | 19.96 | 19.80 | 43.20 | 64.77 |
| Fedora 44 | Large | LuaJIT | 20.30 | 20.12 | 43.79 | 51.37 |
| Arch | Large | LuaJIT | 21.36 | 20.81 | 47.27 | 65.92 |

Each run is 2586 keys. The anchor reproduces the paper's record for that librime (35.26 and 35.16 ms in its two
rounds; 35.16 ms beside Arch's Standard, which was timed in a round of its own), so the figures can be set beside the
paper's. Every run is within the budget.

## Building and testing

```sh
data/build.sh build/data       # once; linux/build.sh runs it when build/data is missing
linux/build.sh                 # writes dist/plime-<VERSION>-linux.run (VERSION, default 0.1.0)
```

- `test/container.sh <IMAGE> <standard|large> <OUT_DIR>`: installs in a fresh container and types the test inputs
  with PinyinLM's headless driver built against the distribution's librime; also runs `tests/smoke.sh`, and checks
  with `test/commit.c` that Control+Return commits the pinyin without the spaces between its syllables (meizuodao,
  juzi for jvzi).
- `test/desktop.sh <IMAGE> <standard|large> <OUT_DIR>`: installs inside an X session (Xvfb, no desktop shell) the
  way a user does, then types into a GTK window with xdotool and takes screenshots of the candidate window.
- `test/hook.sh <IMAGE> <OUT_FILE>`: the LuaJIT plugin's life cycle (install, a package update, switching to
  Standard, uninstalling).
- `test/timing.sh <OUT_DIR> [<IMAGE>:<MODEL>...]`: the per-key time, alone on one core once that core is quiet,
  with an anchor run of the PinyinLM paper's own setup (`paper:standard`); `test/timestats.sh <OUT_DIR>` summarizes
  it, and prints nothing unless the anchor is within 10% of the paper's record. It waits while anything runs on the
  CPUs that share the core's L3 cache (`/sys/devices/system/cpu/cpu6/cache/index3/shared_cpu_list`): run other jobs
  meanwhile under `taskset -c 8-15,24-31`.
- `test/tray.sh <IMAGE> <OUT_FILE>`: turns 简 → 繁 and the emoji switch from fcitx5's tray menu (through its
  dbusmenu, with a stand-in for the panel), restarts fcitx5 and checks that both stayed.
- `test/users.sh <IMAGE> <OUT_FILE>`: several users on one machine: a user created after the install types with
  PLIME from `/etc/skel`, and another user's install brings the first up to date with their own model.

## Licences

The installer contains rime-ice (GPL-3.0), PinyinLM's plugin and models (Apache-2.0), the Windows 11 themes
(Apache-2.0) and librime-lua's source (BSD-3-Clause). fcitx5, fcitx5-rime, librime and LuaJIT come from the
distribution's own repositories and are not redistributed.

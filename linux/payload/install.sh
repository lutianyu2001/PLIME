#!/bin/bash
# PLIME's Linux installer, run from the payload the .run file unpacks (linux/build.sh makes it).
#
# Installs fcitx5, fcitx5-rime and its Lua plugin with the distribution's package manager; puts rime-ice with
# PinyinLM (rime/), the chosen model, the Windows 11 themes and fcitx5's settings into the user's home (home.sh),
# and the same into /etc/skel for users created later; brings the other users who have PLIME up to date with their
# own model; makes fcitx5 the input method of the desktop, deploys Rime and restarts fcitx5.
#
# The Large model needs librime-lua built against LuaJIT: plugin/sync.sh builds it from plugin/librime-lua for the
# librime the system has and puts it in place of the distribution's, and a hook of the package manager runs it
# again after librime or its plugin is updated. The plugin serves every user of the machine: it stays while anyone
# has Large, and the distribution's comes back when nobody does.
#
# usage: install.sh [--model standard|large] [--yes] [--no-session] [--uninstall]
#   --model       skip the question
#   --yes         ask nothing (the model defaults to standard)
#   --no-session  leave the desktop alone: no input method switch, no fcitx5 restart (for tests in containers)
#   --uninstall   put the distribution's Lua plugin back, remove the hook and PLIME's files in /etc/skel; the Rime
#                 directories of the users stay
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
model="" yes=0 session=1 uninstall=0
while [ $# -gt 0 ]; do
  case $1 in
    --model) model=${2:-}; shift 2 ;;
    --model=*) model=${1#--model=}; shift ;;
    --yes|-y) yes=1; shift ;;
    --no-session) session=0; shift ;;
    --uninstall) uninstall=1; shift ;;
    -h|--help) sed -n '2,20p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "unknown option: $1" >&2; exit 2 ;;
  esac
done

case ${LC_ALL:-${LC_MESSAGES:-${LANG:-}}} in zh*) zh=1 ;; *) zh=0 ;; esac
say() { if [ $zh = 1 ]; then printf '%s\n' "$1"; else printf '%s\n' "$2"; fi; }
step() { printf '\n\033[1m==> %s\033[0m\n' "$(say "$1" "$2")"; }
die() { printf '\033[31m%s\033[0m\n' "$(say "$1" "$2")" >&2; exit 1; }

[ "$(id -u)" != 0 ] || die "请用普通用户运行，不要用 sudo。需要管理员权限时会单独询问密码。" \
  "Run this as your normal user, not with sudo. It asks for your password when it needs it."

# --- the distribution ----------------------------------------------------------------------------------------
. /etc/os-release
family=""
for id in $ID ${ID_LIKE:-}; do
  case $id in
    debian|ubuntu) family=debian; break ;;
    fedora) family=fedora; break ;;
    arch) family=arch; break ;;
  esac
done
[ -n "$family" ] || die "暂不支持这个发行版（$PRETTY_NAME）。支持 Debian、Ubuntu、Fedora、Arch 及其衍生版。" \
  "$PRETTY_NAME is not supported. PLIME supports Debian, Ubuntu, Fedora, Arch and their derivatives."

if command -v sudo >/dev/null; then SUDO=(sudo); else SUDO=(su root -c); fi
root() { if [ "${SUDO[0]}" = sudo ]; then sudo "$@"; else su root -c "$(printf '%q ' "$@")"; fi; }

libexec=/usr/local/lib/plime

if [ $uninstall = 1 ]; then
  step "恢复发行版自带的 Lua 插件" "Putting back the distribution's Lua plugin"
  if [ -x $libexec/sync.sh ]; then root $libexec/sync.sh --restore; fi
  if [ -f /etc/skel/.local/share/fcitx5/rime/.plime ]; then
    root rm -rf /etc/skel/.local/share/fcitx5 /etc/skel/.config/fcitx5 \
      /etc/skel/.config/environment.d/90-plime-fcitx5.conf
  fi
  say "已恢复。各用户的 Rime 目录 ~/.local/share/fcitx5/rime 保留未动。" \
    "Done. Each user's Rime directory ~/.local/share/fcitx5/rime is left as it is."
  exit 0
fi

# --- the model ---------------------------------------------------------------------------------------------
if [ -z "$model" ]; then
  if [ $yes = 1 ]; then
    model=standard
  else
    say "选择模型：" "Choose a model:"
    say "  1) 标准（58.6 MB）：论文里的模型，用系统自带的 Lua" \
      "  1) Standard (58.6 MB): the paper's model, on the system's own Lua"
    say "  2) 大（22.1 MB）：更准，需要在本机编译一个 LuaJIT 版插件，约 1 分钟" \
      "  2) Large (22.1 MB): more accurate; builds a LuaJIT plugin on this machine, about a minute"
    while :; do
      read -r -p "$(say '输入 1 或 2 [1]：' 'Enter 1 or 2 [1]: ')" a
      case ${a:-1} in 1) model=standard; break ;; 2) model=large; break ;; esac
    done
  fi
fi
case $model in standard|large) ;; *) die "模型只能是 standard 或 large" "The model is standard or large" ;; esac

# the LuaJIT plugin serves the whole machine: needed while this user or another one who has PLIME uses Large
others=$(root env PLIME_SELF="$(id -un)" bash "$here/home.sh" --models | sort -u | tr '\n' ' ')
jit=0
case "$model $others" in *large*) jit=1 ;; esac

# --- packages ----------------------------------------------------------------------------------------------
# the frontend; optional packages are installed where the distribution has them
case $family in
  debian)
    base=(fcitx5 fcitx5-rime librime-plugin-lua librime-bin)
    opt=(im-config fcitx5-frontend-gtk3 fcitx5-frontend-gtk4 fcitx5-frontend-qt5 fcitx5-frontend-qt6
      fcitx5-config-qt)
    build=(g++ pkg-config librime-dev libluajit-5.1-dev libboost-dev libgoogle-glog-dev libopencc-dev
      libmarisa-dev darts x11proto-dev) ;;
  fedora)
    base=(fcitx5 fcitx5-rime librime-lua librime-tools)
    opt=(fcitx5-autostart fcitx5-gtk fcitx5-qt fcitx5-configtool)
    build=(gcc-c++ pkgconf-pkg-config librime-devel luajit-devel boost-devel glog-devel opencc-devel
      marisa-devel xorg-x11-proto-devel libdnf5-plugin-actions) ;;
  arch)
    base=(fcitx5 fcitx5-rime)
    opt=(fcitx5-gtk fcitx5-qt fcitx5-configtool)
    build=(gcc pkgconf luajit boost opencc marisa xorgproto) ;;
esac
available() { # prints those of the arguments the package manager knows
  case $family in
    debian) for p in "$@"; do apt-cache show "$p" >/dev/null 2>&1 && echo "$p"; done ;;
    fedora) dnf -q repoquery --qf '%{name}\n' "$@" 2>/dev/null | sort -u ;;
    arch) for p in "$@"; do pacman -Si "$p" >/dev/null 2>&1 && echo "$p"; done ;;
  esac
}
step "安装 fcitx5 和 fcitx5-rime" "Installing fcitx5 and fcitx5-rime"
case $family in
  debian) root apt-get update -q ;;
  arch) root pacman -Sy --noconfirm ;;
esac
# the plugin needs librime 1.10 or newer (Ubuntu 24.04, Debian 13, Fedora 41 and later; Arch): older librime-lua
# lacks what it uses
case $family in
  debian) have=$(apt-cache policy librime-plugin-lua | sed -n 's/^ *Candidate: //p') ;;
  fedora) have=$(dnf -q repoquery --latest-limit 1 --qf '%{version}\n' librime 2>/dev/null | head -1) ;;
  arch) have=$(pacman -Si librime | sed -n 's/^Version *: //p') ;;
esac
have=${have#*:}; have=${have%%[+~-]*}
if [ -z "$have" ] || [ "$(printf '%s\n' 1.10.0 "$have" | sort -V | head -1)" != 1.10.0 ]; then
  die "这个系统的 librime 版本是 ${have:-（没有）}，PLIME 需要 1.10 或更新（Ubuntu 24.04、Debian 13、Fedora 41 及以后）。" \
    "This system's librime is ${have:-missing}; PLIME needs 1.10 or newer" \
    "(Ubuntu 24.04, Debian 13, Fedora 41 or later)."
fi
want=("${base[@]}")
[ $jit = 1 ] && want+=("${build[@]}")
mapfile -t extra < <(available "${opt[@]}")
want+=("${extra[@]}")
case $family in
  debian) root env DEBIAN_FRONTEND=noninteractive apt-get install -y "${want[@]}" ;;
  fedora) root dnf install -y "${want[@]}" ;;
  arch) root pacman -S --needed --noconfirm "${want[@]}" ;;
esac

# --- the Lua plugin ----------------------------------------------------------------------------------------
if [ $jit = 1 ]; then
  step "编译 LuaJIT 版 librime-lua（约 1 分钟）" "Building librime-lua against LuaJIT (about a minute)"
  [ $model = large ] || say "本机还有用户用大模型，保留 LuaJIT 版插件。" \
    "Another user of this machine has the Large model, so the LuaJIT plugin stays."
  root mkdir -p $libexec
  root cp -r "$here/plugin/." $libexec/
  root $libexec/sync.sh --install "$family"
elif [ -x $libexec/sync.sh ]; then
  step "恢复发行版自带的 Lua 插件" "Putting back the distribution's Lua plugin"
  root $libexec/sync.sh --restore
fi

# --- fcitx5 stops while its configuration changes ----------------------------------------------------------
running=0
if [ $session = 1 ] && pgrep -u "$(id -u)" -x fcitx5 >/dev/null; then
  running=1
  fcitx5-remote -e 2>/dev/null || pkill -u "$(id -u)" -x fcitx5 || true
  for _ in $(seq 50); do pgrep -u "$(id -u)" -x fcitx5 >/dev/null || break; sleep 0.1; done
fi

# --- the user's home ---------------------------------------------------------------------------------------
step "安装输入方案和主题" "Installing the input schema and the theme"
data=${XDG_DATA_HOME:-$HOME/.local/share}
rime=$data/fcitx5/rime
PLIME_ZH=$zh bash "$here/home.sh" "$data" "${XDG_CONFIG_HOME:-$HOME/.config}" "$model"

# --- deploy ------------------------------------------------------------------------------------------------
step "部署 Rime（约 1 分钟）" "Deploying Rime (about a minute)"
shared=/usr/share/rime-data
if command -v rime_deployer >/dev/null; then
  # librime keeps its log links in the temporary directory under fixed names, and stops at another user's
  logs=$(mktemp -d)
  TMPDIR=$logs rime_deployer --build "$rime" "$shared" "$rime/build" > "$rime/deploy.log" 2>&1 ||
    say "部署没有完成（详见 $rime/deploy.log），fcitx5 启动时会再部署。" \
      "Deploying did not finish (see $rime/deploy.log); fcitx5 deploys again when it starts."
  rm -rf "$logs"
else
  say "没有 rime_deployer，fcitx5 启动时会自己部署。" "No rime_deployer here; fcitx5 deploys when it starts."
fi

# --- users created later, and the others who have PLIME ------------------------------------------------------
step "同步到本机其他用户" "Setting up the other users of this machine"
root env PLIME_ZH=$zh PLIME_SELF="$(id -un)" bash "$here/home.sh" --others "$model"

# --- fcitx5 as the input method ----------------------------------------------------------------------------
relogin=0
if [ $session = 1 ]; then
  step "把 fcitx5 设为输入法" "Making fcitx5 the input method"
  case $family in
    debian)
      if command -v im-config >/dev/null && [ "$(im-config -m 2>/dev/null | sed -n 2p)" != fcitx5 ]; then
        im-config -n fcitx5 && relogin=1
      fi ;;
    fedora)
      if command -v imsettings-switch >/dev/null; then imsettings-switch -q fcitx5 2>/dev/null || true; fi
      relogin=1 ;;
    arch)
      envd=${XDG_CONFIG_HOME:-$HOME/.config}/environment.d
      if [ ! -f "$envd/90-plime-fcitx5.conf" ]; then
        mkdir -p "$envd"
        printf '%s\n' XMODIFIERS=@im=fcitx QT_IM_MODULE=fcitx SDL_IM_MODULE=fcitx GLFW_IM_MODULE=ibus \
          > "$envd/90-plime-fcitx5.conf"
        # KDE Plasma and other Wayland desktops with an input method protocol need no GTK module
        case ${XDG_CURRENT_DESKTOP:-} in *KDE*) ;; *) echo GTK_IM_MODULE=fcitx >> "$envd/90-plime-fcitx5.conf" ;; esac
        relogin=1
      fi ;;
  esac
  # KDE Plasma on Wayland starts the input method itself
  case ${XDG_CURRENT_DESKTOP:-} in *KDE*)
    kw=$(command -v kwriteconfig6 || command -v kwriteconfig5 || true)
    [ -n "$kw" ] && "$kw" --file kwinrc --group Wayland --key InputMethod \
      /usr/share/applications/org.fcitx.Fcitx5.desktop ;;
  esac
  # users created later get the same
  [ -f "$HOME/.xinputrc" ] && root install -D -m 644 "$HOME/.xinputrc" /etc/skel/.xinputrc
  f=${XDG_CONFIG_HOME:-$HOME/.config}/environment.d/90-plime-fcitx5.conf
  [ -f "$f" ] && root install -D -m 644 "$f" /etc/skel/.config/environment.d/90-plime-fcitx5.conf
  if [ -n "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ]; then
    setsid -f fcitx5 -d --replace >/dev/null 2>&1 < /dev/null || true
  fi
fi

step "完成" "Done"
say "模型：$( [ $model = large ] && echo 大 || echo 标准 )。按 Ctrl+空格 切换到 PLIME。" \
  "Model: $model. Press Ctrl+Space to switch to PLIME."
[ $relogin = 1 ] && say "请注销并重新登录一次，让所有程序都用上 fcitx5。" \
  "Log out and back in once, so that every program uses fcitx5."
exit 0

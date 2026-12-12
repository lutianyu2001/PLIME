#!/bin/bash
# Keeps a librime-lua built against LuaJIT in place of the distribution's, for the librime the system has.
# Runs as root from /usr/local/lib/plime (install.sh copies plugin/ there).
#
# usage: sync.sh --install <debian|fedora|arch>   build for the installed librime, put it in place, add the hook
#        sync.sh                                   from the package manager's hook: after librime or its Lua plugin
#                                                  changed, put ours back, rebuilt when librime itself changed
#        sync.sh --restore                         put the distribution's plugin back and remove the hook
#
# State in this directory: librime-lua.so (our build), stamp (the sha256 of the librime.so.1 it was built for).
# librime-lua uses librime's C++ internals, so a plugin is only ever used with the very librime it was built for.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)

libdir=$(pkg-config --variable=libdir rime 2>/dev/null || true)
for d in "$libdir" /usr/lib/x86_64-linux-gnu /usr/lib64 /usr/lib; do
  [ -n "$d" ] && [ -e "$d/librime.so.1" ] && { libdir=$d; break; }
done
plugins=$libdir/rime-plugins
librime_sum() { sha256sum "$(readlink -f "$libdir/librime.so.1")" | cut -d' ' -f1; }

place() { # puts our build in place without touching the file a running fcitx5 has mapped
  install -m 644 "$here/librime-lua.so" "$plugins/.librime-lua.so.plime"
  mv -f "$plugins/.librime-lua.so.plime" "$plugins/librime-lua.so"
}

build() {
  local src=$here/librime-lua
  bash "$here/build.sh" "$src" "$here/librime-lua.so.new"
  mv -f "$here/librime-lua.so.new" "$here/librime-lua.so"
  librime_sum > "$here/stamp"
}

family() { cat "$here/family"; }

hook_install() {
  case $1 in
    debian)
      cat > /etc/apt/apt.conf.d/80plime <<EOF
// PLIME: puts the LuaJIT librime-lua back after librime or its plugin is updated
DPkg::Post-Invoke { "if [ -x $here/sync.sh ]; then $here/sync.sh || true; fi"; };
EOF
      ;;
    fedora)
      mkdir -p /etc/dnf/libdnf5-plugins/actions.d
      cat > /etc/dnf/libdnf5-plugins/actions.d/plime.actions <<EOF
# PLIME: puts the LuaJIT librime-lua back after librime or its plugin is updated
post_transaction:librime*:in::$here/sync.sh
EOF
      ;;
    arch)
      mkdir -p /etc/pacman.d/hooks
      cat > /etc/pacman.d/hooks/plime.hook <<EOF
[Trigger]
Operation = Install
Operation = Upgrade
Type = Package
Target = librime

[Action]
Description = PLIME: putting the LuaJIT librime-lua back
When = PostTransaction
Exec = $here/sync.sh
EOF
      ;;
  esac
}

hook_remove() {
  rm -f /etc/apt/apt.conf.d/80plime /etc/dnf/libdnf5-plugins/actions.d/plime.actions /etc/pacman.d/hooks/plime.hook
}

restore() { # the distribution's own plugin, from its package
  case $(family) in
    debian) apt-get install -y --reinstall -o DPkg::Post-Invoke::= librime-plugin-lua ;;
    fedora) dnf reinstall -y librime-lua ;;
    arch) pacman -S --noconfirm librime ;;
  esac
}

case ${1:-} in
  --install)
    echo "$2" > "$here/family"
    build
    place
    hook_install "$2"
    echo "librime-lua (LuaJIT) is in place: $plugins/librime-lua.so"
    ;;
  --restore)
    hook_remove
    [ -f "$here/family" ] && restore
    rm -rf "$here"
    ;;
  "")
    [ -f "$here/librime-lua.so" ] && [ -f "$here/stamp" ] || exit 0
    [ -e "$libdir/librime.so.1" ] || exit 0
    if [ "$(librime_sum)" != "$(cat "$here/stamp")" ]; then
      echo "PLIME: librime changed; rebuilding librime-lua against LuaJIT"
      if ! build; then
        echo "PLIME: the rebuild failed; the distribution's Lua plugin stays. Run PLIME's installer again." >&2
        exit 0
      fi
      place
    elif ! cmp -s "$here/librime-lua.so" "$plugins/librime-lua.so"; then
      place
    fi
    ;;
  *) echo "usage: $0 [--install <family> | --restore]" >&2; exit 2 ;;
esac

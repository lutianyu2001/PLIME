#!/bin/bash
# Checks the LuaJIT plugin's life cycle in a fresh container of a distribution: the installer with Large puts our
# librime-lua in place; the package manager reinstalling librime's Lua plugin puts the distribution's back, and our
# hook puts ours back again; the installer with Standard, and --uninstall after Large, put the distribution's back
# and remove the hook.
#
# usage: linux/test/hook.sh <IMAGE> <OUT_FILE>
# Env: DIST (the directory holding the installer; default dist)
# Prints one line a step, "ok" or "FAIL", into <OUT_FILE>, which ends with PASS or FAIL.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/../.." && pwd)
image=$1 out=$(realpath -m "$2")
mkdir -p "$(dirname "$out")"
podman run --rm -v "$(realpath "${DIST:-$root/dist}"):/dist:ro" "$image" bash -c '
. /etc/os-release
for id in $ID ${ID_LIKE:-}; do case $id in debian|ubuntu|fedora|arch) fam=$id; break ;; esac; done
case $fam in
  debian|ubuntu) export DEBIAN_FRONTEND=noninteractive
    apt-get update -qq && apt-get install -y -qq sudo binutils >/dev/null
    reinstall() { apt-get install -y -qq --reinstall librime-plugin-lua >/dev/null 2>&1; } ;;
  fedora) dnf install -y -q sudo binutils >/dev/null
    reinstall() { dnf reinstall -y -q librime-lua >/dev/null 2>&1; } ;;
  arch) pacman -Syu --noconfirm -q sudo binutils >/dev/null 2>&1
    reinstall() { pacman -S --noconfirm librime >/dev/null 2>&1; } ;;
esac
useradd -m u
printf "Defaults !pam_acct_mgmt\nu ALL=(ALL) NOPASSWD: ALL\n" > /etc/sudoers.d/u
run=$(ls -t /dist/plime-*-linux.run | head -n 1)
inst() { sudo -u u -H env LANG=C.UTF-8 sh "$run" --yes --no-session "$@" > /tmp/inst.log 2>&1; }
lib=
runtime() { # the Lua runtime the installed plugin links
  [ -n "$lib" ] || lib=$(ldconfig -p | sed -n "s/.*librime\.so\.1 .*=> //p" | head -1)
  readelf -d "$(dirname "$(readlink -f "$lib")")/rime-plugins/librime-lua.so" | grep -o "lib[a-z]*jit\|liblua" | head -1
}
fail=0
check() { if [ "$2" = "$3" ]; then echo "ok   $1 ($2)"; else echo "FAIL $1: $2, expected $3"; fail=1; fi; }
inst --model large || { echo "FAIL install large"; tail -20 /tmp/inst.log; exit 1; }
check "large installs LuaJIT" "$(runtime)" libluajit
reinstall
check "package reinstall, hook puts it back" "$(runtime)" libluajit
inst --model standard || { echo "FAIL install standard"; exit 1; }
check "standard restores the distribution plugin" "$(runtime)" liblua
hooks="/etc/apt/apt.conf.d/80plime /etc/dnf/libdnf5-plugins/actions.d/plime.actions /etc/pacman.d/hooks/plime.hook"
check "standard removes the hook" "$(ls $hooks 2>/dev/null | wc -l)" 0
inst --model large >/dev/null
check "large again" "$(runtime)" libluajit
inst --uninstall
check "uninstall restores the distribution plugin" "$(runtime)" liblua
[ $fail = 0 ] && echo PASS || echo FAIL
' > "$out" 2>&1
cat "$out"

#!/bin/bash
# The installer on a machine with several users, in a fresh container: u installs Large; v, created afterwards,
# never runs the installer; w installs Standard. Checks that v gets PLIME from /etc/skel and types with it, that
# w's run brings u up to date with u's own model and keeps the LuaJIT plugin for u, and that everyone's files are
# their own. Prints one line a check and PASS or FAIL.
#
# usage: linux/test/users.sh <IMAGE> <OUT_FILE>
# Env: DIST (the directory holding the installer; default dist), RIME_LM (default ../PinyinLM beside this repository)
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/../.." && pwd)
image=$1 outf=$(realpath -m "$2")
RIME_LM=${RIME_LM:-$root/../PinyinLM}
src=$(mktemp -d)
trap 'rm -rf "$src"' EXIT
git -C "$RIME_LM" show 20dc4f7e0fee0215a7d4ed720a25c180e7989221:pinyinlm/sentence/driver.c > "$src/driver.c"
curl -fsSL https://raw.githubusercontent.com/rime/librime/1.10.0/src/rime_api.h > "$src/rime_api.h"
chmod -R a+rX "$src"
mkdir -p "$(dirname "$outf")"
podman run --rm -v "$(realpath "${DIST:-$root/dist}"):/dist:ro" -v "$src:/src:ro" "$image" bash -c '
set -e
. /etc/os-release
for id in $ID ${ID_LIKE:-}; do case $id in debian|ubuntu|fedora|arch) fam=$id; break ;; esac; done
case $fam in
  debian|ubuntu) export DEBIAN_FRONTEND=noninteractive
    apt-get update -qq && apt-get install -y -qq sudo gcc binutils >/dev/null ;;
  fedora) dnf install -y -q sudo gcc binutils >/dev/null ;;
  arch) pacman -Syu --noconfirm -q sudo gcc binutils >/dev/null 2>&1 || true ;;
esac
printf "Defaults !pam_acct_mgmt\n" > /etc/sudoers.d/0
run=$(ls -t /dist/plime-*-linux.run | head -n 1)
inst() { sudo -u $1 -H env LANG=C.UTF-8 sh "$run" --model $2 --yes --no-session > /tmp/inst-$1.log 2>&1 < /dev/null; }
ok=1
check() { if [ "$2" = "$3" ]; then echo "ok   $1"; else echo "FAIL $1: got [$2], want [$3]"; ok=0; fi; }
jit() {
  local lib; lib=$(ldconfig -p | sed -n "s/.*librime\.so\.1 .*=> //p" | head -1)
  if readelf -d "$(dirname "$lib")/rime-plugins/librime-lua.so" 2>/dev/null | grep -q luajit; then echo luajit
  else echo lua; fi; }
first() { # USER KEYS: the first candidate the user gets for KEYS from their own Rime directory
  sudo -u $1 /tmp/driver /home/$1/.local/share/fcitx5/rime rime_ice 1 <<< "$2" 2>/dev/null |
    awk "/^  0 /{sub(/^  0 /, \"\"); split(\$0, a, \"\t\"); print a[1]; exit}"; }

useradd -m u; echo "u ALL=(ALL) NOPASSWD: ALL" > /etc/sudoers.d/u
inst u large || { echo "FAIL u: install"; tail -n 20 /tmp/inst-u.log; exit 1; }
lib=$(ldconfig -p | sed -n "s/.*librime\.so\.1 .*=> //p" | head -1)
gcc -O1 -o /tmp/driver /src/driver.c -I/src "$lib"
check "u: the plugin is LuaJIT" "$(jit)" luajit
check "skel: model large" "$(grep "^model=" /etc/skel/.local/share/fcitx5/rime/.plime)" model=large

useradd -m v
check "v: PLIME from /etc/skel" "$(grep "^model=" /home/v/.local/share/fcitx5/rime/.plime)" model=large
check "v: its files are its own" "$(find /home/v ! -user v | wc -l)" 0
check "v: the theme is set" "$(grep -c "^Theme=win11-light" /home/v/.config/fcitx5/conf/classicui.conf)" 1
check "v: types woxiangchifanle" "$(first v woxiangchifanle)" 我想吃饭了

echo old > /home/u/.local/share/fcitx5/rime/rime_ice.schema.yaml
# as an older installer left it: no emoji_cleared in the marker, emoji on saved by rime-ice
U=/home/u/.local/share/fcitx5/rime
echo model=large > $U/.plime
printf "%s\n" "var:" "  option:" "    ascii_punct: false" "    emoji: true" "  previously_selected_schema: rime_ice" \
  > $U/user.yaml
useradd -m w; echo "w ALL=(ALL) NOPASSWD: ALL" > /etc/sudoers.d/w
inst w standard || { echo "FAIL w: install"; tail -n 20 /tmp/inst-w.log; exit 1; }
check "w: model standard" "$(grep "^model=" /home/w/.local/share/fcitx5/rime/.plime)" model=standard
check "w: the plugin stays LuaJIT for u" "$(jit)" luajit
check "u: brought up to date" "$(sha256sum < /home/u/.local/share/fcitx5/rime/rime_ice.schema.yaml)" \
  "$(sha256sum < /home/w/.local/share/fcitx5/rime/rime_ice.schema.yaml)"
check "u: keeps its model" "$(grep "^model=" /home/u/.local/share/fcitx5/rime/.plime)" model=large
check "u: its files are its own" "$(find /home/u ! -user u | wc -l)" 0
check "u: types jintiantianqizhenhao" "$(first u jintiantianqizhenhao)" 今天天气真好
check "w: types woxiangchifanle" "$(first w woxiangchifanle)" 我想吃饭了
check "u: the saved emoji state cleared" \
  "$(grep -c "emoji:" $U/user.yaml) $(grep -c "ascii_punct: false" $U/user.yaml)" "0 1"
sed -i "s/^    ascii_punct: false/&\n    emoji: true/" $U/user.yaml
inst w standard || { echo "FAIL w: second install"; exit 1; }
check "u: a choice made since stays" "$(grep -c "emoji: true" $U/user.yaml)" 1

[ $ok = 1 ] && echo PASS || echo FAIL
' > "$outf" 2>&1 < /dev/null || true
tail -n 1 "$outf"

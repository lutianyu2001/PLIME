#!/bin/bash
# Turns Rime's switches from fcitx5's tray menu, as a user clicks them, restarts fcitx5 and checks that they stayed.
# The container has no desktop shell, so a small StatusNotifierWatcher stands in for the panel; fcitx5 registers
# its tray item with it, and the menu items are clicked through the item's dbusmenu (com.canonical.dbusmenu).
#
# usage: linux/test/tray.sh <IMAGE> <OUT_FILE>
#   e.g. linux/test/tray.sh docker.io/library/ubuntu:24.04 build/linux/tray/ubuntu.txt
# Env: DIST (the directory holding the installer; default dist)
# Writes <OUT_FILE>: the menu before and after, user.yaml's options, and PASS or FAIL lines.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/../.." && pwd)
image=$1 out=$(realpath -m "$2")
mkdir -p "$(dirname "$out")"
dist=$(realpath "${DIST:-$root/dist}")
podman run --rm -v "$dist:/dist:ro" -v "$here/tray.py:/tray.py:ro" "$image" bash -c '
set -e
. /etc/os-release
for id in $ID ${ID_LIKE:-}; do case $id in debian|ubuntu|fedora|arch) fam=$id; break ;; esac; done
case $fam in
  debian|ubuntu) export DEBIAN_FRONTEND=noninteractive
    apt-get update -qq && apt-get install -y -qq sudo xvfb dbus-x11 xdotool zenity python3-gi >/dev/null ;;
  fedora) dnf install -y -q sudo xorg-x11-server-Xvfb dbus-x11 xdotool zenity python3-gobject >/dev/null ;;
  arch) pacman -Syu --noconfirm -q sudo xorg-server-xvfb xdotool zenity python-gobject >/dev/null 2>&1 || true ;;
esac
useradd -m u
printf "Defaults !pam_acct_mgmt\nu ALL=(ALL) NOPASSWD: ALL\n" > /etc/sudoers.d/u
cat > /home/u/session.sh <<"EOF"
set -e
exec 2> /tmp/session.err
trap "grep -v \"^[IEW]20\\|dbus-daemon\" /tmp/session.err | tail -n 15" EXIT
set -x
export DISPLAY=:1 GTK_IM_MODULE=fcitx QT_IM_MODULE=fcitx XMODIFIERS=@im=fcitx
Xvfb :1 -screen 0 800x600x24 >/dev/null 2>&1 &
sleep 2
python3 /tray.py watch &
sh "$(ls -t /dist/plime-*-linux.run | head -n 1)" --yes > /tmp/install.log 2>&1 < /dev/null ||
  { tail /tmp/install.log; exit 1; }
focus() {
  for _ in $(seq 60); do fcitx5-remote >/dev/null 2>&1 && break; sleep 1; done
  zenity --entry --title=PLIME --text=PLIME >/dev/null 2>&1 &
  sleep 4
  xdotool windowfocus --sync "$(xdotool search --sync --name PLIME | head -1)" || true
  for _ in $(seq 30); do fcitx5-remote -s rime || true; [ "$(fcitx5-remote -n)" = rime ] && break; sleep 1; done
  sleep 2
}
focus
echo "menu before:"; python3 /tray.py list
python3 /tray.py click 简 繁
python3 /tray.py click 😄 || python3 /tray.py click emoji
sleep 1
echo "menu after the clicks:"; python3 /tray.py list
pkill -x zenity || true
fcitx5-remote -e || true
sleep 3
fcitx5 -d >/dev/null 2>&1
focus
echo "menu after a restart:"; python3 /tray.py list
echo "user.yaml:"; grep -A8 "^  option:" ~/.local/share/fcitx5/rime/user.yaml || true
EOF
chown u /home/u/session.sh
sudo -u u -H dbus-run-session -- bash /home/u/session.sh
' > "$out" 2>&1 < /dev/null || echo "SESSION FAILED" >> "$out"
check() { # NAME WANT
  if grep -A20 "^menu after a restart:" "$out" | grep -q "$2"; then echo "PASS $1" >> "$out"
  else echo "FAIL $1" >> "$out"; fi
}
check "traditional stays after a restart" "繁 → 简"
check "emoji stays after a restart" "😄 → 😑"
grep -q "^FAIL\|SESSION FAILED" "$out" && { tail -n 30 "$out"; exit 1; }
tail -n 3 "$out"

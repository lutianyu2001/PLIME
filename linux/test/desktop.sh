#!/bin/bash
# Runs dist/plime-<VERSION>-linux.run (the newest) inside an X session in a container (Xvfb and a D-Bus session, no
# desktop shell), the way a user runs it from a terminal: the installer itself switches the input method and starts
# fcitx5. Then types into a GTK 4 text field (zenity) with xdotool and takes screenshots of the candidate window.
#
# usage: linux/test/desktop.sh <IMAGE> <standard|large> <OUT_DIR> [<KEYS>...]
#   e.g. linux/test/desktop.sh docker.io/library/ubuntu:24.04 large build/linux/desktop/ubuntu-24.04-large
# Writes into <OUT_DIR>: install.log, <n>-<keys>.png (the screen with the candidates of each input),
# committed.png (the text field after the last input is committed), sentence_maker.log (the plugin's log:
# SENTENCE_MAKER_LOG), rime.log (librime's log), fcitx5.log.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/../.." && pwd)
image=$1 model=$2 out=$(realpath -m "$3")
shift 3
keys=${*:-woxiangchifanle jintiantianqizhenhao quguangzhouwanba}
mkdir -p "$out"

podman run --rm -v "$root/dist:/dist:ro" -v "$out:/out" -e KEYS="$keys" -e MODEL="$model" "$image" bash -c '
set -e
. /etc/os-release
for id in $ID ${ID_LIKE:-}; do case $id in debian|ubuntu|fedora|arch) fam=$id; break ;; esac; done
case $fam in
  debian|ubuntu) export DEBIAN_FRONTEND=noninteractive
    apt-get update -qq && apt-get install -y -qq sudo xvfb dbus-x11 xdotool x11-apps imagemagick zenity \
      fonts-noto-cjk locales >/dev/null
    sed -i "s/^# *zh_CN.UTF-8/zh_CN.UTF-8/" /etc/locale.gen && locale-gen >/dev/null ;;
  fedora) dnf install -y -q sudo xorg-x11-server-Xvfb dbus-x11 xdotool xwd ImageMagick zenity \
      google-noto-sans-cjk-fonts glibc-langpack-zh >/dev/null ;;
  arch) pacman -Syu --noconfirm -q sudo xorg-server-xvfb xdotool xorg-xwd imagemagick zenity noto-fonts-cjk \
      >/dev/null 2>&1 || true
    sed -i "s/^#zh_CN.UTF-8/zh_CN.UTF-8/" /etc/locale.gen && locale-gen >/dev/null ;;
esac
useradd -m u
chmod 777 /out
printf "Defaults !pam_acct_mgmt\nu ALL=(ALL) NOPASSWD: ALL\n" > /etc/sudoers.d/u
cat > /home/u/session.sh <<"EOF"
set -ex
exec 2> /out/session.log
export LANG=zh_CN.UTF-8 DISPLAY=:1 SENTENCE_MAKER_LOG=/tmp/sentence_maker.log
Xvfb :1 -screen 0 1000x600x24 >/dev/null 2>&1 &
sleep 2
sh "$(ls -t /dist/plime-*-linux.run | head -n 1)" --model "$MODEL" > /out/install.log 2>&1 < /dev/null
# what im-config, the desktop or the session start would set for the programs of a new login
export GTK_IM_MODULE=fcitx QT_IM_MODULE=fcitx XMODIFIERS=@im=fcitx
for _ in $(seq 60); do fcitx5-remote >/dev/null 2>&1 && break; sleep 1; done
zenity --entry --title=PLIME --text="PinyinLM" --width=600 > /tmp/entry.txt 2> /out/zenity.log &
sleep 5
set +e
w=$(xdotool search --sync --name PLIME | head -1)
xdotool windowfocus --sync "$w"
sleep 1
xwd -root -silent | convert xwd:- /out/0-opened.png
# the rime addon loads a moment after fcitx5 answers
for _ in $(seq 30); do fcitx5-remote -s rime; [ "$(fcitx5-remote -n)" = rime ] && break; sleep 1; done
sleep 1
n=0
for k in $KEYS; do
  n=$((n + 1))
  xdotool type --delay 120 "$k"
  sleep 3
  xwd -root -silent | convert xwd:- /out/$n-$k.png
  xdotool key space
  sleep 1
done
xwd -root -silent | convert xwd:- /out/committed.png
fcitx5-remote -n > /out/im.txt
EOF
chown u /home/u/session.sh
sudo -u u -H env MODEL="$MODEL" KEYS="$KEYS" dbus-run-session -- bash /home/u/session.sh || echo "SESSION FAILED"
cp /tmp/sentence_maker.log /out/ 2>/dev/null || true
cat /tmp/rime.fcitx-rime.INFO /tmp/*.INFO 2>/dev/null > /out/rime.log || true
ls /out
'

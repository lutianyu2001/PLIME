#!/bin/bash
# Runs dist/plime-<VERSION>-linux.run (the newest) in a fresh container of a distribution, as a user with sudo,
# the way a user would
# (--yes --no-session: no desktop in a container), then types test inputs into the installed Rime with PinyinLM's
# headless driver (pinyinlm/sentence/driver.c), built in the container against the distribution's librime.
#
# usage: linux/test/container.sh <IMAGE> <standard|large> <OUT_DIR>
#   e.g. linux/test/container.sh docker.io/library/ubuntu:24.04 large build/linux/test/ubuntu-24.04-large
# Env: RIME_LM (default ../PinyinLM beside this repository), INPUTS (a file of key sequences, one a line; default the first 100 web
#      test cases of PinyinLM's timing runs, v11/test100.tsv, without their contexts)
#      DIST (the directory holding the installer; default dist), DATA (the data the installer was built from, which
#      tests/smoke.sh checks against; default build/data)
#
# Writes into <OUT_DIR>: install.log, versions.txt (librime, librime-lua, LuaJIT, fcitx5), top1.tsv (keys, first
# candidate), smoke.txt (tests/smoke.sh with the chosen model), maps.txt (the Lua runtime the driver process
# mapped), commit.txt (Control+Return on meizuodao and jvzi commits the letters without the syllables' spaces:
# ok or FAIL a line, then PASS or FAIL), rime-errors.txt (librime's error log, when there is one). The per-key
# time is timing.sh's.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/../.." && pwd)
image=$1 model=$2 out=$(realpath -m "$3")
RIME_LM=${RIME_LM:-$root/../PinyinLM}
rime_lm_commit=20dc4f7e0fee0215a7d4ed720a25c180e7989221
mkdir -p "$out/src"
git -C "$RIME_LM" show "$rime_lm_commit:pinyinlm/sentence/driver.c" > "$out/src/driver.c"
curl -fsSL https://raw.githubusercontent.com/rime/librime/1.10.0/src/rime_api.h > "$out/src/rime_api.h"
if [ -n "${INPUTS:-}" ]; then cp "$INPUTS" "$out/src/inputs.txt"
else
  git -C "$RIME_LM" show "$rime_lm_commit:experiments/scratch-c2b6707c/v11/test100.tsv" |
    cut -f1 > "$out/src/inputs.txt"
fi

cp "$here/commit.c" "$out/src/commit.c"
podman run --rm -v "$(realpath "${DIST:-$root/dist}"):/dist:ro" -v "$root/tests:/tests:ro" \
  -v "$(realpath "${DATA:-$root/build/data}"):/data:ro" -v "$out:/out" "$image" bash -c '
set -e
. /etc/os-release
for id in $ID ${ID_LIKE:-}; do case $id in debian|ubuntu|fedora|arch) fam=$id; break ;; esac; done
case $fam in
  debian|ubuntu) export DEBIAN_FRONTEND=noninteractive
    apt-get update -qq && apt-get install -y -qq sudo gcc procps binutils bc perl >/dev/null ;;
  fedora) dnf install -y -q sudo gcc procps-ng binutils bc perl >/dev/null ;;
  arch) pacman -Syu --noconfirm -q sudo gcc procps-ng binutils bc perl >/dev/null ;;
esac
useradd -m u
printf "Defaults !pam_acct_mgmt\nu ALL=(ALL) NOPASSWD: ALL\n" > /etc/sudoers.d/u
run=$(ls -t /dist/plime-*-linux.run | head -n 1)
sudo -u u -H env LANG=C.UTF-8 sh "$run" --model '"$model"' --yes --no-session > /out/install.log 2>&1 ||
  { echo "INSTALL FAILED"; tail -30 /out/install.log; exit 1; }
lib=$(ldconfig -p | sed -n "s/.*librime\.so\.1 .*=> //p" | head -1)
plugin=$(dirname "$(readlink -f "$lib")")/rime-plugins/librime-lua.so
{
  echo "os	$PRETTY_NAME"
  echo "librime	$(readlink -f "$lib")"
  runtime=$(readelf -d "$plugin" | grep -o "lib[a-z]*jit[^]]*\|liblua[^]]*" | tr "\n" " ")
  echo "librime-lua	$plugin $(sha256sum "$plugin" | cut -c1-12) $runtime"
  if [ -f /usr/local/lib/plime/stamp ]; then echo "plime	$(cat /usr/local/lib/plime/librime-lua/COMMIT)"; fi
  case $fam in
    debian|ubuntu)
      dpkg-query -W librime1t64 librime1 librime-plugin-lua fcitx5 fcitx5-rime libluajit-5.1-2 2>/dev/null ;;
    fedora) rpm -q librime librime-lua fcitx5 fcitx5-rime luajit ;;
    arch) pacman -Q librime fcitx5 fcitx5-rime luajit 2>/dev/null ;;
  esac
} > /out/versions.txt || true
gcc -O1 -o /tmp/driver /out/src/driver.c -I/out/src "$lib"
r=/home/u/.local/share/fcitx5/rime
cp /out/src/inputs.txt /tmp/inputs.txt; chmod 644 /tmp/inputs.txt
sudo -u u env DRIVER_SMAPS=/tmp/smaps /tmp/driver $r rime_ice 1 < /tmp/inputs.txt > /tmp/run1.txt 2> /out/driver.err
awk "/^> /{k=\$2} /^  0 /{sub(/^  0 /,\"\"); split(\$0,a,\"\t\"); print k \"\t\" a[1]}" /tmp/run1.txt > /out/top1.tsv
grep -o "/[^ ]*\(luajit\|liblua\)[^ ]*" /tmp/smaps | sort -u > /out/maps.txt || true
cp $r/deploy.log /out/ 2>/dev/null || true
gcc -O1 -o /tmp/commit /out/src/commit.c -I/out/src "$lib"
printf "%s\n" "meizuodao{Control+Return}" "jvzi{Control+Return}" |
  sudo -u u /tmp/commit $r rime_ice > /tmp/commit.tsv 2>> /out/driver.err || true
{
  cok=1
  while IFS="	" read -r keys want; do
    got=$(awk -F "\t" -v k="$keys" "\$1 == k {print \$2}" /tmp/commit.tsv)
    if [ "$got" = "$want" ]; then echo "ok   $keys: $got"; else echo "FAIL $keys: [$got], want [$want]"; cok=0; fi
  done <<< "meizuodao{Control+Return}	meizuodao
jvzi{Control+Return}	juzi"
  [ $cok = 1 ] && echo PASS || echo FAIL
} > /out/commit.txt
for f in /tmp/*.ERROR /tmp/rime*.ERROR; do [ -e "$f" ] && cat "$f" >> /out/rime-errors.txt; done 2>/dev/null || true
cp -r /data /tmp/data && chmod -R a+rX /tmp/data
sudo -u u bash /tests/smoke.sh /tmp/data '"$model"' /tmp/driver > /out/smoke.txt 2>&1 || true
echo "smoke: $(tail -1 /out/smoke.txt), commit: $(tail -1 /out/commit.txt)"
echo "inputs $(wc -l < /tmp/inputs.txt), first candidates $(wc -l < /out/top1.tsv)"
'
cat "$out/versions.txt"
echo "maps: $(cat "$out/maps.txt" | tr '\n' ' ')"

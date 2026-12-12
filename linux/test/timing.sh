#!/bin/bash
# The per-key time of PLIME as the Linux installer sets it up: for each distribution and model, a container gets
# dist/plime-<VERSION>-linux.run (the newest) installed (--yes --no-session) and PinyinLM's headless driver built
# against the distribution's librime. The driver types the inputs key by key, each case with its context as the
# PinyinLM paper times them (SENTENCE_MAKER_CONTEXT_PROPERTY=1), alone on one core (DRIVER_KEY_TIMES), holding
# a lock on that core, once the core's two hardware threads have been at least 95% idle and the other CPUs
# that share its L3 cache at least 90%, over the same 5 s; a run after which the sibling thread or the others were
# below that is repeated, up to four times. Each run's first pass deploys and builds the model's kernel cache
# untimed. The run host:<MODEL> times this machine's own librime and Lua plugin instead, with PinyinLM's driver
# for them (pinyinlm/sentence/driver.1.10.0) and the data in build/data. The run paper:standard is the anchor: the
# PinyinLM paper's own setup on that librime (rank_eval.py run as PinyinLM's v29/librime-new/time.sh ran it, with
# lua-fixed and cap4.yaml), whose record test/timestats.sh checks before it reports anything.
#
# usage: linux/test/timing.sh <OUT_DIR> [<IMAGE>:<MODEL>...]
#   default: paper:standard, then Ubuntu 24.04, Debian 13, Fedora, Arch, each with standard and large
# Env: CORE (default 6), RIME_LM, INPUTS (keys<TAB>context
#      a line; default the first 100 web test cases of PinyinLM's timing runs, v11/test100.tsv), DIST (the
#      directory holding the installer; default dist)
# Writes <OUT_DIR>/<name>/times.tsv (keys so far, ms, ms in get_context), <OUT_DIR>/timing.log (each try's idle
# shares, start and end; wait.log a line every 5 minutes while it waits); timing.log ends with TIMINGDONE. A run
# already "ok" in timing.log is skipped. test/timestats.sh summarizes the times.
set -uo pipefail
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/../.." && pwd)
out=$(realpath -m "$1"); shift
CORE=${CORE:-6}
RIME_LM=${RIME_LM:-$root/../PinyinLM}
dist=$(realpath "${DIST:-$root/dist}")
rime_lm_commit=20dc4f7e0fee0215a7d4ed720a25c180e7989221
runs=("$@")
if [ ${#runs[@]} = 0 ]; then
  runs=(paper:standard)
  for i in ubuntu:24.04 debian:13 fedora:latest archlinux:latest; do
    runs+=("docker.io/library/$i:standard" "docker.io/library/$i:large")
  done
fi
mkdir -p "$out/src"
git -C "$RIME_LM" show "$rime_lm_commit:pinyinlm/sentence/driver.c" > "$out/src/driver.c"
curl -fsSL https://raw.githubusercontent.com/rime/librime/1.10.0/src/rime_api.h > "$out/src/rime_api.h"
if [ -n "${INPUTS:-}" ]; then cp "$INPUTS" "$out/src/inputs.txt"
else
  git -C "$RIME_LM" show "$rime_lm_commit:experiments/scratch-c2b6707c/v11/test100.tsv" |
    cut -f1,2 > "$out/src/inputs.txt"
fi
chmod -R a+rX "$out/src"
log=$out/timing.log
# the CPUs that share the core's L3 cache: the core's own two hardware threads, and the rest
ccx=$(awk -F, '{for (i = 1; i <= NF; i++) {n = split($i, r, "-"); for (c = r[1]; c <= r[n]; c++) print c}}' \
  "/sys/devices/system/cpu/cpu$CORE/cache/index3/shared_cpu_list")
pair=$(tr ',-' '\n\n' < "/sys/devices/system/cpu/cpu$CORE/topology/thread_siblings_list" | sort -u)
sib=$(printf '%s\n' $pair | grep -vx "$CORE" | head -n 1)
rest=$(printf '%s\n' $ccx | grep -vxF "$(printf '%s\n' $pair)" | sed 's/^/cpu/' | tr '\n' ' ')
# drive DIR [TIMES]: the driver types the inputs, each with its context, into the Rime directory DIR
drive_env='SENTENCE_MAKER_CONTEXT_PROPERTY=1 DRIVER_NO_FULL_CHECK=1'
for r in "${runs[@]}"; do
  image=${r%:*} model=${r##*:}
  name=$(basename "${image%%:*}")-$(echo "${image##*:}" | tr -c 'a-z0-9.\n' -)-$model
  case $image in host|paper) name=$image-$model ;; esac
  grep -q "^$name ok" "$log" 2>/dev/null && continue
  c=plime-timing-$$
  if [ "$image" = paper ]; then
    E=$RIME_LM/experiments/scratch-c2b6707c
    timed="taskset -c $CORE python3 -I $RIME_LM/pinyinlm/sentence/rank_eval.py run $E/rime/ice $E/v11/test100.tsv \
      $out/$name/out --yaml $E/v29/yaml/cap4.yaml --lua $E/v29/librime-new/lua-fixed --jobs 1 --top 1 \
      --driver $RIME_LM/pinyinlm/sentence/driver.1.10.0 --old-librime --env DRIVER_KEY_TIMES=$out/$name/times.tsv \
      > $out/$name/run.log 2>&1"
    mkdir -p "$out/$name"
  elif [ "$image" = host ]; then
    # this machine's own librime and Lua plugin, with PinyinLM's driver for them; the data as the installer has it
    u=$out/$name/user
    rm -rf "$u"; mkdir -p "$u"; cp -r "$root/build/data/rime/." "$u/"
    cp "$root/build/data/models/$model/pinyinlm.safetensors" "$u/"
    timed="env $drive_env DRIVER_KEY_TIMES=$out/$name/times.tsv taskset -c $CORE \
      $RIME_LM/pinyinlm/sentence/driver.1.10.0 $u rime_ice 1 < $out/src/inputs.txt > /dev/null 2>&1"
    env $drive_env "$RIME_LM/pinyinlm/sentence/driver.1.10.0" "$u" rime_ice 1 < "$out/src/inputs.txt" \
      > /dev/null 2>&1 || { echo "$name SETUP FAILED $(date +%T)" >> "$log"; continue; }
  else
    podman rm -f "$c" >/dev/null 2>&1
    podman run -d --name "$c" -v "$dist:/dist:ro" -v "$out:/out" "$image" sleep infinity >/dev/null
    podman exec -e MODEL="$model" -e DRIVE="$drive_env" "$c" bash -c '
set -e
. /etc/os-release
for id in $ID ${ID_LIKE:-}; do case $id in debian|ubuntu|fedora|arch) fam=$id; break ;; esac; done
case $fam in
  debian|ubuntu) export DEBIAN_FRONTEND=noninteractive
    apt-get update -qq && apt-get install -y -qq sudo gcc util-linux >/dev/null ;;
  fedora) dnf install -y -q sudo gcc util-linux >/dev/null ;;
  arch) pacman -Syu --noconfirm -q sudo gcc util-linux >/dev/null 2>&1 || true ;;
esac
useradd -m u
printf "Defaults !pam_acct_mgmt\nu ALL=(ALL) NOPASSWD: ALL\n" > /etc/sudoers.d/u
run=$(ls -t /dist/plime-*-linux.run | head -n 1)
sudo -u u -H env LANG=C.UTF-8 sh "$run" --model $MODEL --yes --no-session > /tmp/install.log 2>&1
lib=$(ldconfig -p | sed -n "s/.*librime\.so\.1 .*=> //p" | head -1)
gcc -O1 -o /tmp/driver /out/src/driver.c -I/out/src "$lib"
cp /out/src/inputs.txt /tmp/inputs.txt && chmod 644 /tmp/inputs.txt
# untimed: deploys and builds the kernel cache
sudo -u u env $DRIVE /tmp/driver /home/u/.local/share/fcitx5/rime rime_ice 1 < /tmp/inputs.txt > /dev/null 2>&1
' || { echo "$name SETUP FAILED $(date +%T)" >> "$log"; podman rm -f "$c" >/dev/null; continue; }
    timed="podman exec $c bash -c 'sudo -u u env $drive_env DRIVER_KEY_TIMES=/tmp/times.tsv taskset -c $CORE \
      /tmp/driver /home/u/.local/share/fcitx5/rime rime_ice 1 < /tmp/inputs.txt > /dev/null 2>&1 &&
      cp /tmp/times.tsv /out/$name/times.tsv'"
  fi
  mkdir -p "$out/$name"
  for try in 1 2 3 4; do
    # Inside the lock: wait until the cache's CPUs are quiet, time, sample them again; prints the idle shares
    q=$(flock "/tmp/plime-core$CORE.lock" bash -c '
        # the least idle share, in percent over the same 5 s, of each of two lists of CPUs (cpuN names)
        quiet() { local a b; a=$(grep "^cpu[0-9]" /proc/stat); sleep 5; b=$(grep "^cpu[0-9]" /proc/stat)
          printf "%s\n" "$a" "--" "$b" | awk -v A=" $1 " -v B=" $2 " '"'"'
            /^--/ {after = 1; next}
            {i = $5 + $6; t = $2 + $3 + $4 + $5 + $6 + $7 + $8 + $9}
            !after {i0[$1] = i; t0[$1] = t; next}
            {d = t - t0[$1]; s = d > 0 ? int(100 * (i - i0[$1]) / d) : 100
              if (index(A, " " $1 " ") && (a == "" || s < a)) a = s
              if (index(B, " " $1 " ") && (b == "" || s < b)) b = s}
            END {print (a == "" ? 100 : a), (b == "" ? 100 : b)}'"'"'; }
        n=0
        while :; do
          set -- $(quiet "cpu'"$CORE"' cpu'"$sib"'" "'"$rest"'")
          [ "$1" -ge 95 ] && [ "$2" -ge 90 ] && break
          [ $((n++ % 60)) = 0 ] && echo "$(date +%T) '"$name"' waiting, idle $1% $2%" >> "'"$out"'/wait.log"
        done
        b="$1 $2" t0=$(date +%T)
        '"$timed"'
        echo "$b $(quiet "cpu'"$sib"'" "'"$rest"'") $t0 $(date +%T)"')
    set -- $q
    echo "$name try $try: idle core $1%, rest $2%; after: sibling $3%, rest $4%; $5 to $6" >> "$log"
    if [ "${3:-0}" -ge 95 ] && [ "${4:-0}" -ge 90 ]; then echo "$name ok" >> "$log"; break; fi
    [ $try = 4 ] && echo "DISTURBED $name" >> "$log"
  done
  case $image in host|paper) ;; *) podman rm -f "$c" >/dev/null ;; esac
done
echo TIMINGDONE >> "$log"

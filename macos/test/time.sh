#!/bin/bash
# macos/test/time.sh: per-key time of the installed package's two engines on this Mac, measured as the PinyinLM
# paper measures it (PinyinLM's timing driver typing its Mac cases one key at a time in one process; Table 2 and
# PinyinLM experiments/scratch-c2b6707c/v29/macs). The engines are the package's plugins, loaded through shim.c, with
# its Rime data and models, read from /Library/Application Support/PLIME where the package installed them, or from
# SHARE=<DIR> (the same files out of an uninstalled package: pkgutil --expand-full <PKG> <X>, then
# SHARE="<X>/core.pkg/Payload/Library/Application Support/PLIME"). Fcitx5 for macOS 0.4.2 must be installed: the
# plugins link its libraries.
#
# usage (on the Mac): macos/test/time.sh <RIME_LM_FILES> <OUT_DIR> [LOADMAX]
#   <RIME_LM_FILES>  pinyinlm/sentence/{driver.c,rime_api.h,rank_eval.py} and
#                    experiments/scratch-c2b6707c/v29/macs/test100-e20.tsv of PinyinLM at the commit data/build.sh
#                    names, laid out as in PinyinLM (git -C <RIME_LM> archive <COMMIT> <those paths> | tar -x -C <DIR>)
#   LOADMAX          a run starts when the 1-minute load is below it (default 2.5), and counts when the load, read
#                    every 15 s, stayed below 1.5 x LOADMAX; otherwise it runs again, 5 times at most
# Two rounds, alternating standard and large. Writes <OUT_DIR>/times-<engine>-<round>.tsv (key, ms),
# menus-<engine>-<round>.jsonl, time.log, env.txt, and stats.txt: keys of inputs of at least 5 keys (Table 2) and
# each case's first key, mean / p95 / p99 / max ms and the share over 100 ms. PYTHON names a Python 3.12 or newer.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
[ $# -ge 2 ] || { echo "usage: $0 <RIME_LM_FILES> <OUT_DIR> [LOADMAX]" >&2; exit 2; }
files=$(cd "$1" && pwd)
mkdir -p "$2"
out=$(cd "$2" && pwd)
max=${3:-2.5}
py=${PYTHON:-python3}
share=${SHARE:-/Library/Application Support/PLIME}
arch=$(uname -m)
sent=$files/pinyinlm/sentence
cases=$files/experiments/scratch-c2b6707c/v29/macs/test100-e20.tsv

{ sw_vers; sysctl -n machdep.cpu.brand_string hw.memsize; cat "$share/VERSION"; } > "$out/env.txt"
clang -O2 -o "$out/driver" "$sent/driver.c" "$here/shim.c" -I"$sent"
for e in standard large; do
  plugin=rime-$arch
  [ $e = large ] && plugin=rime-jit-$arch
  rm -rf "$out/engine-$e" "$out/user-$e"
  mkdir -p "$out/engine-$e"
  tar xjf "$share/plugins/$plugin.tar.bz2" -C "$out/engine-$e"
  cp -R "$share/rime" "$out/user-$e"
  cp "$share/models/$e/pinyinlm.safetensors" "$out/user-$e/"
  echo "$e: $(PLIME_LIBRIME="$out/engine-$e/lib/fcitx5/librime.so" "$out/driver" --version)" >> "$out/env.txt"
done

load() { sysctl -n vm.loadavg | awk '{print $2}'; }
one() { # one <ENGINE> <ROUND>
  local e=$1 n=$1-$2 try=0 b hi s rc
  grep -q "^$n ok" "$out/time.log" 2>/dev/null && return
  while :; do
    try=$((try + 1))
    while [ "$(load | awk -v m="$max" '{print ($1 < m)}')" != 1 ]; do sleep 20; done
    b=$(load); echo "$b" > "$out/$n.load"
    ( while :; do sleep 15; load >> "$out/$n.load"; done ) & s=$!
    rc=0
    PLIME_LIBRIME="$out/engine-$e/lib/fcitx5/librime.so" "$py" "$sent/rank_eval.py" run "$out/user-$e" "$cases" \
      "$out/run-$n" --driver "$out/driver" --old-librime --jobs 1 --top 1 \
      --env DRIVER_KEY_TIMES="$out/times-$n.tsv" > "$out/run-$n.log" 2>&1 || rc=$?
    kill $s; wait $s 2>/dev/null || true
    load >> "$out/$n.load"
    hi=$(sort -n "$out/$n.load" | tail -1); rm -f "$out/$n.load"
    [ $rc = 0 ] || { echo "FAIL $n" >> "$out/time.log"; return; }
    cp "$out/run-$n/menus.jsonl" "$out/menus-$n.jsonl"
    [ "$(echo "$hi" | awk -v m="$max" '{print ($1 < 1.5 * m)}')" = 1 ] && break
    echo "$n try $try under load: load $b, highest $hi $(date +%T)" >> "$out/time.log"
    [ $try -ge 5 ] && break
  done
  echo "$n ok: load $b, highest $hi $(date +%T)" >> "$out/time.log"
}
for r in 1 2; do
  for e in standard large; do one $e $r; done
done
"$py" - "$out" > "$out/stats.txt" <<'EOF'
import statistics as st, sys, os
out = sys.argv[1]
for e in ("standard", "large"):
    for first in (False, True):
        for r in (1, 2):
            p = os.path.join(out, f"times-{e}-{r}.tsv")
            if not os.path.exists(p):
                continue
            v = [float(l.split("\t")[1]) for l in open(p, encoding="utf-8")
                 if (len(l.split("\t")[0]) == 1) == first and (first or len(l.split("\t")[0]) >= 5)]
            q = st.quantiles(v, n=100)
            tag = "first key" if first else "keys >= 5"
            print(f"{e:8s} {tag:9s} {r}  n {len(v):5d}  mean {st.mean(v):6.1f}  p95 {q[94]:6.1f}  p99 {q[98]:6.1f}  "
                  f"max {max(v):6.1f}  >100 ms {sum(x > 100 for x in v)}")
EOF
cat "$out/stats.txt"
echo ALLDONE >> "$out/time.log"

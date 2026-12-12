#!/usr/bin/env bash
# android/test/time-phone.sh: PinyinLM's per-key time in PLIME on a phone, typed on its on-screen keyboard.
#
# usage: android/test/time-phone.sh <CASES.tsv> <OUT_DIR>
#
# With PLIME installed and selected as the input method, and E14's field app (e14.field) and tapper on the phone:
# turns on the plugin's timing log (sentence_maker/timing_log: timing.tsv) with a rime_ice.custom.yaml of its own in the
# Rime user directory, restarts the app so that Rime deploys it, types the cases (type-phone.py), pulls the log and
# removes the file again; a rime_ice.custom.yaml of the user's would be lost, so the user directory must have none. Writes <OUT_DIR>/typed.tsv, timing.tsv (the plugin's line a key: input length, ms, ...) and
# summary.txt (per-key ms over keys whose input has at least 5 letters, as PinyinLM reports it, and over all keys).
# Environment: ANDROID_SERIAL (adb's, when more than one device is connected), PLIME_PACKAGE, E14_PHONE (see type-phone.py)
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
[ $# -eq 2 ] || { echo "usage: $0 <CASES.tsv> <OUT_DIR>" >&2; exit 2; }
cases=$1; mkdir -p "$2"; out=$(cd "$2" && pwd)
[ -n "${ANDROID_SERIAL:-}" ] && export ANDROID_SERIAL
P=${PLIME_PACKAGE:-io.github.lutianyu2001.plime}
U=/sdcard/Android/data/$P/files/data/rime
IME=$P/org.fcitx.fcitx5.android.input.FcitxInputMethodService
a() { adb -s "$ANDROID_SERIAL" shell "$@" < /dev/null; }

restart() { # after am force-stop the system binds an input method again only once it is selected again
  a "am force-stop e14.field; am force-stop $P; ime set com.baidu.input_huawei/.ImeService >/dev/null"
  a "ime set $IME >/dev/null"
  a "am start -n e14.field/.Main >/dev/null"; sleep 3; a "input tap 500 380"
}
deployed() { # waits until Rime's built schema has (1) or lacks (0) the timing log
  for _ in $(seq 120); do
    n=$(a "grep -c timing_log $U/build/rime_ice.schema.yaml 2>/dev/null" | tr -d '\r' || true)
    [ "$1" = 1 ] && [ "${n:-0}" -ge 1 ] && return 0
    [ "$1" = 0 ] && [ "${n:-0}" = 0 ] && return 0
    sleep 1
  done
  echo "Rime did not deploy the timing log change" >&2; exit 1
}

if a "ls $U/rime_ice.custom.yaml" > /dev/null 2>&1; then
  echo "$U/rime_ice.custom.yaml exists: move it away first" >&2; exit 1
fi
a "printf 'patch:\\n  sentence_maker/timing_log: timing.tsv\\n' > $U/rime_ice.custom.yaml; rm -f $U/timing.tsv"
restart; deployed 1; sleep 5
a "dumpsys battery | grep temperature" | tee "$out/battery.txt"
python3 -I "$here/type-phone.py" "$cases" "$out/typed.tsv" < /dev/null
adb -s "$ANDROID_SERIAL" pull "$U/timing.tsv" "$out/timing.tsv" > /dev/null < /dev/null
a "dumpsys battery | grep temperature" | tee -a "$out/battery.txt"
a "rm -f $U/rime_ice.custom.yaml $U/timing.tsv"
restart; deployed 0
python3 -I - "$out/timing.tsv" > "$out/summary.txt" <<'EOF'
import statistics as st, sys
rows = [l.split("\t") for l in open(sys.argv[1], encoding="utf-8")]
for name, v in (("keys >= 5", [float(r[1]) for r in rows if int(r[0]) >= 5]),
                ("all keys", [float(r[1]) for r in rows])):
    q = st.quantiles(v, n=100)
    print(f"{name}: n {len(v)}  mean {st.mean(v):.1f}  median {st.median(v):.1f}  p95 {q[94]:.1f}  p99 {q[98]:.1f}"
          f"  max {max(v):.1f}  over 100 ms {100 * sum(x > 100 for x in v) / len(v):.2f}%")
EOF
cat "$out/summary.txt"

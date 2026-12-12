"""Types cases into PLIME on the phone with its on-screen keyboard and commits each with the space bar, so that the
plugin's per-key times (sentence_maker/timing_log: timing.tsv in the Rime user directory) are those of the app as a
user types. A case's taps are sent with no gap between them; the script waits until the plugin has logged all of the
case's keys (a line a key) before the space bar. Taps go through PinyinLM's E14 tapper into E14's one-field app
(e14.field), as PinyinLM's timing of fcitx5-android 0.1.3 did; the key centres are those of fcitx5-android's keyboard
on the Huawei Mate X2 (1160x2700, folded).

usage: python3 -I type-phone.py CASES.tsv OUT.tsv   (CASES: keys<TAB>...; OUT: n, keys, the text the case added)
env:   E14_PHONE  PinyinLM's e14/phone directory (phone.py, keymap.py); ANDROID_SERIAL
       PLIME_PACKAGE  the app's package (default io.github.lutianyu2001.plime)
"""
import os, sys, time
sys.path.insert(0, os.environ["E14_PHONE"])
from keymap import rows
from phone import Tapper, Field, guard, sh

KEYS = rows([("qwertyuiop", 58, 116, 1910), ("asdfghjkl", 116, 116, 2090), ("zxcvbnm", 232, 116, 2276)])
SPACE = (636, 2476)
PACKAGE = os.environ.get("PLIME_PACKAGE", "io.github.lutianyu2001.plime")
TIMING = f"/sdcard/Android/data/{PACKAGE}/files/data/rime/timing.tsv"


def logged():
    x = sh(f"wc -l < {TIMING} 2>/dev/null").strip()
    return int(x) if x.isdigit() else 0


cases, out = sys.argv[1], sys.argv[2]
tp, fd = Tapper(), Field()
with open(out, "w", encoding="utf-8") as f:
    for i, line in enumerate(open(cases, encoding="utf-8")):
        keys = line.rstrip("\n").split("\t")[0]
        guard(i)
        if i % 10 == 0:
            fd.clear()
            time.sleep(0.5)
        n0, before = fd.get()
        want = logged() + len(keys)
        tp.taps([KEYS[c] for c in keys], 0)
        t0 = time.time()
        while logged() < want:
            if time.time() - t0 > 120:
                sys.exit(f"case {i}: {logged() - want + len(keys)} of {len(keys)} keys logged")
        tp.taps([SPACE], 0)
        moved, text = fd.settle(n0)
        added = text[len(before):] if text.startswith(before) else text
        f.write(f"{i}\t{keys}\t{added}\n")
        f.flush()
        print(i, keys[:20], added[:30] if moved else "NOT COMMITTED", flush=True)

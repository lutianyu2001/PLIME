"""windows/test/stats.py: summarizes time-win.sh's per-key times as the PinyinLM paper does (PinyinLM
experiments/scratch-c2b6707c/v29/macs/stats.py): keys typed from the fifth on, mean / p50 / p95 / p99 / slowest in
ms and the keys over 100 ms; and whether the two rounds of a model gave the same first candidates.
usage: python3 stats.py <OUT_DIR>   (time-win.sh's out/ directory, copied here)"""
import json
import statistics as st
import sys
from pathlib import Path

out = Path(sys.argv[1])
print("| model | round | keys | mean | p50 | p95 | p99 | max | over 100 ms |")
print("|---|---|---|---|---|---|---|---|---|")
for model in ("standard", "large"):
    for r in (1, 2):
        p = out / f"times-{model}-{r}.tsv"
        if not p.exists():
            continue
        v = [float(f[1]) for f in (l.rstrip("\n").split("\t") for l in open(p, encoding="utf-8")) if len(f[0]) >= 5]
        q = st.quantiles(v, n=100)
        over = sum(x > 100 for x in v)
        print(f"| {model} | {r} | {len(v)} | {st.mean(v):.1f} | {q[49]:.1f} | {q[94]:.1f} | {q[98]:.1f} | "
              f"{max(v):.1f} | {over} ({100 * over / len(v):.2f}%) |")


def firsts(path):
    """Each case's first candidate, by the case's keys and context (menus.jsonl of rank_eval.py)."""
    rows = [json.loads(l) for l in open(path, encoding="utf-8")]
    return {(r["keys"], r["context"]): (r["menu"] or [""])[0] for r in rows}


for model in ("standard", "large"):
    a, b = (out / f"out-{model}-{r}" / "menus.jsonl" for r in (1, 2))
    if a.exists() and b.exists():
        fa, fb = firsts(a), firsts(b)
        same = sum(fa[k] == fb.get(k) for k in fa)
        print(f"{model}: first candidates equal in both rounds for {same} of {len(fa)} cases")

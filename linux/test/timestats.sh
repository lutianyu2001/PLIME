#!/bin/bash
# Prints mean, p50, p99 and max per key, in ms, without each case's first key, for each times.tsv test/timing.sh
# wrote (keys<TAB>ms, as the driver's DRIVER_KEY_TIMES writes it; a case's first key is its one-key line).
#
# Nothing is printed unless the anchor, the run paper-standard, is there and its mean is within 10% of the paper's
# record on this machine's librime 1.10.0 (35.21 ms: PinyinLM's v29/librime-new/README.md, 35.26 and 35.16 in two
# rounds): a gap between the record and the anchor lies in the measuring, not in what is measured.
#
# usage: linux/test/timestats.sh <TIMING_DIR>
record=35.21
stats() { # FILE NAME
  awk -F'\t' 'length($1) > 1 {print $2}' "$1" | sort -n |
    awk -v n="$2" '{a[NR] = $1; s += $1}
      END {printf "%s\t%d\t%.2f\t%.2f\t%.2f\t%.2f\n", n, NR, s / NR, a[int(NR * .5 + .5)],
        a[int(NR * .99 + .5)], a[NR]}'
}
anchor=$1/paper-standard/times.tsv
[ -s "$anchor" ] || { echo "no anchor run ($anchor): time paper:standard first" >&2; exit 1; }
mean=$(stats "$anchor" paper | cut -f3)
if ! awk -v m="$mean" -v r=$record 'BEGIN {exit !(m >= r * 0.9 && m <= r * 1.1)}'; then
  echo "the anchor's mean is $mean ms against the record's $record: the measuring is off, nothing reported" >&2
  exit 1
fi
for f in "$1"/*/times.tsv; do stats "$f" "$(basename "$(dirname "$f")")"; done

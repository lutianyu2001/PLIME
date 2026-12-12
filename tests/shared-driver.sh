#!/usr/bin/env bash
# tests/shared-driver.sh <PREFIX> <OUT> [EXTRA_RPATH]: builds PinyinLM's headless driver (driver.c at data/build.sh's
# rime_lm_commit) against the librime installed under PREFIX, as PinyinLM's build_driver.sh does, but taking Rime's
# shared data directory from RIME_SHARED_DIR (default /usr/share/rime-data), for tests/smoke.sh's shared mode.
set -euo pipefail
[ $# -ge 2 ] || { echo "usage: $0 <PREFIX> <OUT> [EXTRA_RPATH]" >&2; exit 2; }
RIME_LM=${RIME_LM:-$(cd "$(dirname "$0")/.." && pwd)/../PinyinLM}
commit=$(sed -n 's/^rime_lm_commit=\([0-9a-f]*\).*/\1/p' "$(dirname "$0")/../data/build.sh")
t=$(mktemp -d); trap 'rm -rf "$t"' EXIT
old='traits.shared_data_dir = "/usr/share/rime-data";'
new='traits.shared_data_dir = getenv("RIME_SHARED_DIR") ? getenv("RIME_SHARED_DIR") : "/usr/share/rime-data";'
git -C "$RIME_LM" show "$commit:pinyinlm/sentence/driver.c" | sed "s|$old|$new|" > "$t/driver.c"
grep -q RIME_SHARED_DIR "$t/driver.c" || { echo "driver.c sets its shared directory differently now" >&2; exit 1; }
prefix=$1 out=$2
gcc -O1 -o "$out" -include stdlib.h "$t/driver.c" -I"$prefix/include" -L"$prefix/lib" -lrime \
  -Wl,--disable-new-dtags,-rpath,"$prefix/lib${3:+:$3}"
"$out" --version

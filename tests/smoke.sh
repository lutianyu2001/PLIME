#!/usr/bin/env bash
# tests/smoke.sh <DATA_DIR> <standard|large> <DRIVER> [shared]: types a few inputs into a headless Rime set up from
# data/build.sh's output with the chosen model, and checks each first candidate and the deployed schema (its name,
# PinyinLM among its translators), and that a switch turned by a key binding is saved. DRIVER is PinyinLM's headless
# driver (pinyinlm/sentence/driver.c) built against the librime to test: one whose librime-lua uses Lua 5.4 for
# standard, LuaJIT for large (the plugin then loads charmodel_jit.lua). The data and the model go into the user
# directory; with shared, into the shared data directory instead, with a rime_ice.custom.yaml of the user's in the user
# directory (page_size 7), which must still apply: DRIVER must then take its shared directory from RIME_SHARED_DIR
# (tests/shared-driver.sh builds one). The first input also deploys, which takes a while. Prints each input's time, the
# sentence maker's log line and the menu; ends with PASS or FAIL.
set -uo pipefail
[ $# -eq 3 ] || [ $# -eq 4 ] && [ "${4:-shared}" = shared ] \
  || { echo "usage: $0 <DATA_DIR> <standard|large> <DRIVER> [shared]" >&2; exit 2; }
data=$1 model=$2 driver=$3
user=$(mktemp -d); common=$(mktemp -d); log=$(mktemp); trap 'rm -rf "$user" "$common" "$log"' EXIT
if [ $# -eq 4 ]; then
  cp -r "$data/rime/." "$common/" && cp "$data/models/$model/pinyinlm.safetensors" "$common/"
  printf 'patch:\n  menu/page_size: 7\n' > "$user/rime_ice.custom.yaml"
  export RIME_SHARED_DIR=$common
else
  cp -r "$data/rime/." "$user/" && cp "$data/models/$model/pinyinlm.safetensors" "$user/"
fi
now() { perl -MTime::HiRes=time -e 'printf "%.3f\n", time'; } # GNU and BSD date differ on fractions of a second
fail=0
# keys, then the first candidate expected
while IFS=$'\t' read -r keys want; do
  : > "$log"; t0=$(now)
  menu=$(printf '%s\n' "$keys" | SENTENCE_MAKER_LOG="$log" "$driver" "$user" rime_ice 3 2>/dev/null)
  got=$(printf '%s\n' "$menu" | awk -F '\t' 'NR == 2 { sub(/^ *0 /, "", $1); print $1 }')
  printf '== %s (%s s): %s\n' "$keys" "$(awk -v a="$t0" -v b="$(now)" 'BEGIN { printf "%.1f", b - a }')" "$got"
  tail -1 "$log"
  [ "$got" = "$want" ] || { echo "   expected $want"; fail=1; }
done <<'CASES'
nihao	你好
ngshide	嗯是的
woxiangchifanle	我想吃饭了
jintiantianqizhenhao	今天天气真好
CASES
grep -q . "$log" || { echo "no line from the sentence maker: is it loaded?"; fail=1; }
# a switch turned by a key binding (Control+Shift+4, simplified and traditional) is saved for the next session:
# Rime restores what user.yaml holds, and its output would need OpenCC's data, which a test engine may lack
printf '{Control+Shift+4}\n' | "$driver" "$user" rime_ice 1 > /dev/null 2>&1
grep -q '^    traditionalization: true$' "$user/user.yaml" 2> /dev/null \
  || { echo "the traditional switch turned by Control+Shift+4 was not saved in user.yaml"; fail=1; }
built=$user/build/rime_ice.schema.yaml
grep -q '^  name: PLIME$' "$built" || { echo "the deployed schema is not named PLIME"; fail=1; }
grep -q 'lua_translator@\*sentence_maker' "$built" || { echo "the deployed schema has no sentence maker"; fail=1; }
if [ $# -eq 4 ]; then
  grep -q '^  page_size: 7$' "$built" || { echo "the user's rime_ice.custom.yaml did not apply"; fail=1; }
  [ -e "$user/pinyinlm.safetensors.cache" ] || [ "$model" = large ] \
    || { echo "no kernel cache in the user directory"; fail=1; }
fi
[ $fail = 0 ] && echo PASS || { echo FAIL; exit 1; }

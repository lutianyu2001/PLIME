#!/usr/bin/env bash
# data/build.sh: the Rime data every platform's package installs.
#
# usage: data/build.sh <OUT_DIR>
#
# Writes into <OUT_DIR> (emptied first):
#   rime/                 the Rime data, which an installer puts into the frontend's shared data directory (or the
#                         user directory, where a frontend has no shared one the installer may write): rime-ice at the
#                         commit the paper evaluated, with the standard readings its dictionary lacks (ng 嗯, hng 哼
#                         and 8 more) and 7 words of 和 read huo it lacks, the plugin's Lua files (charmodel_jit.lua
#                         too, which the plugin loads under LuaJIT), PLIME's processors (lua/plime_*.lua), and PLIME's
#                         configuration, plime.yaml: PinyinLM first among the translators, its word ranking after
#                         rime-ice's filters, pinned candidates cleared, the schema shown as PLIME, its switches' states
#                         the symbols PLIME Web shows, emoji off until the user turns them on (rime-ice starts them on;
#                         the choice is saved, as PLIME Web's), and a switch in switcher/save_options saved however it
#                         is turned (librime saves it only from its own switcher menu, not from a key binding or a
#                         frontend's menu), and Control+Return committing the pinyin without the spaces between its
#                         syllables. rime_ice.schema.yaml takes it with a root __patch, followed by the user's
#                         own rime_ice.custom.yaml, which therefore still applies on top. Deployed, it gives the schema
#                         PinyinLM's pinyinlm/sentence/setup_user.sh sets up at rime_lm_commit, apart from the name, the
#                         switches and PLIME's processors (tests/same.sh checks it). It does not hold the model.
#                         Two things differ from what the paper measured: the standard readings, and the plugin's
#                         charge on 17 characters typed alone with a rare reading (sentence_maker/reading_share), with
#                         the words above, which PinyinLM's experiments E55, E83 and E91 added after the paper's runs.
#   models/standard/pinyinlm.safetensors   4x384 with its n-gram table: the paper's model, for the stock
#                                          librime-lua (Lua 5.4).
#   models/large/pinyinlm.safetensors      12x512 without a table, for a librime-lua built against LuaJIT.
#   SHA256SUMS
# An installer copies rime/ and the chosen model next to it, under the name pinyinlm.safetensors, which plime.yaml
# names. Both models have that name, so switching needs no change of configuration. The plugin looks for its files
# in the user directory first, then in the shared one, and writes its kernel cache (pinyinlm.safetensors.cache)
# into the user directory; the cache carries the model's fingerprint and is rebuilt when the model changes.
# A user directory must not hold files of the same names as rime/'s, which would take their place: in particular
# no rime_ice.custom.yaml left from an install that put PLIME's patch there (its patch would apply twice).
#
# Environment:
#   RIME_LM          PinyinLM's repository (default ../PinyinLM beside this repository); its files are read at RIME_LM_COMMIT, never
#                    from its working tree
#   RIME_ICE_GIT     a clone of iDvel/rime-ice, cloned there if missing (default: build/cache/rime-ice)
#   MODEL_STANDARD, MODEL_LARGE   the two model files (defaults: PinyinLM's models/)
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
root=$(dirname "$here")
[ $# -eq 1 ] || { echo "usage: $0 <OUT_DIR>" >&2; exit 2; }
out=$1

rime_ice_commit=ec9fcfc1da840902373c73ca82aa505d7bab2bdf # rime-ice of 2026-04-06, the one the paper evaluated
# PinyinLM's plugin, readings and models
rime_lm_commit=20dc4f7e0fee0215a7d4ed720a25c180e7989221
RIME_LM=${RIME_LM:-$root/../PinyinLM}
RIME_ICE_GIT=${RIME_ICE_GIT:-$root/build/cache/rime-ice}
MODEL_STANDARD=${MODEL_STANDARD:-$RIME_LM/models/pinyinlm.safetensors}
MODEL_LARGE=${MODEL_LARGE:-$RIME_LM/models/pinyinlm-12x512.safetensors}

rm -rf "$out"
mkdir -p "$out/rime" "$out/models/standard" "$out/models/large"

if [ ! -d "$RIME_ICE_GIT" ]; then
  git clone -q --filter=blob:none --no-checkout https://github.com/iDvel/rime-ice "$RIME_ICE_GIT"
fi
git -C "$RIME_ICE_GIT" archive "$rime_ice_commit" | tar -x -C "$out/rime"
# what a Rime user directory does not need
rm -rf "$out/rime/.github" "$out/rime/others" "$out/rime/go.work" "$out/rime/.gitignore"

show() { git -C "$RIME_LM" show "$rime_lm_commit:pinyinlm/sentence/$1"; }

# Whatever setup_user.sh at rime_lm_commit changes in rime-ice is changed here too, the same way: tests/same.sh
# compares the two directories.
# The standard readings rime-ice's dictionary lacks, and the syllables ng (嗯) and hng (哼) typed as written.
if git -C "$RIME_LM" cat-file -e "$rime_lm_commit:pinyinlm/sentence/standard-readings.tsv" 2>/dev/null; then
  show standard-readings.tsv >> "$out/rime/cn_dicts/8105.dict.yaml"
  # words that use a character's lesser reading, which the plugin's charge on that character alone leaves alone
  if git -C "$RIME_LM" cat-file -e "$rime_lm_commit:pinyinlm/sentence/lesser-reading-words.tsv" 2>/dev/null; then
    show lesser-reading-words.tsv >> "$out/rime/cn_dicts/base.dict.yaml"
  fi
  sed -i -e '/^    - erase\/\^ng\$\/ /d' \
    -e 's#^\(    - derive/(\[qwrtypsdfg\)h\(jklzxcbnm\])(\[aeio\])ng\$/\$1ng/\)#\1\2#' "$out/rime/rime_ice.schema.yaml"
fi
for f in sentence_maker.lua charmodel.lua charmodel_jit.lua; do show "$f" > "$out/rime/lua/$f"; done
cp "$here/lua/plime_save_options.lua" "$here/lua/plime_script_text.lua" "$out/rime/lua/"

cat > "$out/rime/plime.yaml" <<'YAML'
# PLIME's configuration of rime-ice, which rime_ice.schema.yaml takes with __patch. Keep your own changes in
# rime_ice.custom.yaml in the user directory: they apply after these.
patch:
  engine/processors/@before 0: lua_processor@*plime_save_options
  engine/processors/@before 1: lua_processor@*plime_script_text
  engine/translators/@before 0: lua_translator@*sentence_maker
  engine/filters/+:
    - lua_filter@*sentence_maker*rank
  pin_cand_filter: []
  sentence_maker/model: pinyinlm.safetensors
  schema/name: PLIME
  switches/@0/states: [文, A]
  switches/@1/states: [。, ","]
  switches/@2/states: [简, 繁]
  switches/@3/states: [😑, 😄]
  switches/@4/states: [🌙, 🌕]
  switches/@3/reset: null
YAML
# plime.yaml names rime-ice's switches by place: their states are the symbols PLIME Web shows for each switch
want='ascii_mode ascii_punct traditionalization emoji full_shape'
got=$(awk '/^switches:/ { on = 1; next } on && /^[^ #]/ { exit } on && /^  - name:/ { print $3 }' \
  "$out/rime/rime_ice.schema.yaml" | head -5 | tr '\n' ' ')
[ "$got" = "$want " ] || { echo "rime-ice's first switches are $got, not $want" >&2; exit 1; }
# a root __patch stops Rime's own patch from the user's rime_ice.custom.yaml, so the list names that one too
if grep -q '^__patch' "$out/rime/rime_ice.schema.yaml"; then
  echo "rime_ice.schema.yaml has a __patch already" >&2; exit 1
fi
printf '\n__patch:\n  - plime:/patch\n  - rime_ice.custom:/patch?\n' >> "$out/rime/rime_ice.schema.yaml"

cp "$MODEL_STANDARD" "$out/models/standard/pinyinlm.safetensors"
cp "$MODEL_LARGE" "$out/models/large/pinyinlm.safetensors"

(cd "$out" && find . -type f ! -name SHA256SUMS -print0 | LC_ALL=C sort -z | xargs -0 sha256sum > SHA256SUMS)
echo "built $out (rime-ice $rime_ice_commit, PinyinLM $rime_lm_commit)"

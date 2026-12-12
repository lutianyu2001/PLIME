#!/usr/bin/env bash
# tests/same.sh <DATA_DIR>: data/build.sh's rime/ against the user directory PinyinLM's setup_user.sh makes at the same
# PinyinLM commit. They may differ only in what build.sh leaves out (rime-ice's .github, others, go.work, .gitignore), in
# charmodel_jit.lua, which setup_user.sh does not copy, in PLIME's processors (lua/plime_*.lua), and in where the patch
# is: setup_user.sh's rime_ice.custom.yaml against build.sh's plime.yaml (with the schema's name, its switches' states
# and PLIME's processors) and the __patch at the end of rime_ice.schema.yaml that takes it.
set -euo pipefail
RIME_LM=${RIME_LM:-$(cd "$(dirname "$0")/.." && pwd)/../PinyinLM}
commit=$(sed -n 's/^rime_lm_commit=\([0-9a-f]*\).*/\1/p' "$(dirname "$0")/../data/build.sh")
ice=$(sed -n 's/^rime_ice_commit=\([0-9a-f]*\).*/\1/p' "$(dirname "$0")/../data/build.sh")
t=$(mktemp -d); trap 'rm -rf "$t"' EXIT
git -C "$RIME_LM" archive "$commit" pinyinlm/sentence | tar -x -C "$t"
touch "$t/pinyinlm/sentence/driver" && chmod +x "$t/pinyinlm/sentence/driver" # setup_user.sh only checks it is there
sh "$t/pinyinlm/sentence/setup_user.sh" "${RIME_ICE_GIT:-$(dirname "$0")/../build/cache/rime-ice}" "$t/user" \
  sentence_maker pinyinlm.safetensors
grep -q "$ice" "$t/pinyinlm/sentence/setup_user.sh" \
  || { echo "rime-ice commit differs from setup_user.sh's" >&2; exit 1; }
rm -rf "$t/user/.github" "$t/user/others" "$t/user/go.work" "$t/user/.gitignore"
sed -n '/^patch:/,$p' "$1/rime/plime.yaml" |
  grep -v -e '^  schema/name: ' -e '^  switches/@' -e 'lua_processor@\*plime_' > "$t/custom.yaml"
printf '\n__patch:\n  - plime:/patch\n  - rime_ice.custom:/patch?\n' > "$t/patch.yaml"
diff -r -x charmodel_jit.lua -x 'plime_*.lua' -x rime_ice.custom.yaml -x plime.yaml -x rime_ice.schema.yaml \
  "$t/user" "$1/rime" \
  && diff "$t/user/rime_ice.custom.yaml" "$t/custom.yaml" \
  && diff <(cat "$t/user/rime_ice.schema.yaml" "$t/patch.yaml") "$1/rime/rime_ice.schema.yaml" && echo SAME

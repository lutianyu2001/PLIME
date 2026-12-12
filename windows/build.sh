#!/usr/bin/env bash
# windows/build.sh: PLIME's Windows installer, one .exe.
#
# usage: windows/build.sh <OUT_DIR>
#
# Writes <OUT_DIR>/plime-<VERSION>-windows-x64.exe. Runs on Linux; makensis (NSIS 3.13) and 7-Zip come from this
# directory's pixi environment. What goes in:
#   - Weasel 0.17.4's own installer (weasel-0.17.4.0-installer.exe), run silently by ours;
#   - for the Standard model, rime.dll of librime 1.18.0's own Clang x64 release (rime-1.18.0-Windows-clang-x64.7z:
#     librime-lua 6da5d6c with Lua 5.4.9, librime-octagram 57d18b9, librime-predict 920bd41);
#   - for the Large model, rime.dll built against LuaJIT by .github/workflows/windows-librime-luajit.yml;
#   - the Rime data and both models from data/build.sh, and the theme themes/weasel/plime_weasel.yaml, which the
#     staged weasel.yaml takes with __patch (before the user's weasel.custom.yaml, so that Weasel's settings win);
#   - entries.nsh: what the installer puts into Weasel's shared data directory, one line an entry, for the installer
#     and its uninstaller (rime-ice's opencc\ files one by one, since Weasel ships an opencc\ of its own).
# Downloads are kept in build/cache/windows/ and checked against the hashes below.
#
# Environment:
#   DATA             data/build.sh's output (default build/data; built there when missing)
#   RIME_DLL_LUAJIT  the LuaJIT rime.dll (default: the artifact of the newest successful run of the workflow on
#                    main, downloaded with gh)
#   VERSION          the installer's version (default 0.1.0)
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
root=$(dirname "$here")
[ $# -eq 1 ] || { echo "usage: $0 <OUT_DIR>" >&2; exit 2; }
mkdir -p "$1"
out=$(cd "$1" && pwd)
VERSION=${VERSION:-0.1.0}
DATA=${DATA:-$root/build/data}
cache=$root/build/cache/windows
repo=lutianyu2001/PLIME

weasel_url=https://github.com/rime/weasel/releases/download/0.17.4/weasel-0.17.4.0-installer.exe
weasel_sha=cf509534a8f5f8af9c98ed7cbb8f135439f145a8cbe7e50ede42bb5b5ab45c29
librime_url=https://github.com/rime/librime/releases/download/1.18.0/rime-1.18.0-Windows-clang-x64.7z
librime_sha=9e4ae245deb58a3e74b54ef340d794e8297063b01332c366a7966702387582ab

fetch() { # url sha256 -> path in the cache
  local f
  f="$cache/$(basename "$1")"
  if [ ! -f "$f" ] || ! echo "$2  $f" | sha256sum -c --status; then
    curl -fsSL -o "$f.part" "$1" && mv "$f.part" "$f"
    echo "$2  $f" | sha256sum -c --status || { echo "checksum mismatch: $f" >&2; exit 1; }
  fi
  echo "$f"
}

mkdir -p "$cache"
[ -f "$DATA/SHA256SUMS" ] || "$root/data/build.sh" "$DATA"
(cd "$DATA" && sha256sum -c --quiet SHA256SUMS)

stage=$out/stage
rm -rf "$stage"
mkdir -p "$stage/engine/standard" "$stage/engine/large"
cp "$(fetch "$weasel_url" "$weasel_sha")" "$stage/weasel-installer.exe"
(cd "$here" && pixi run --frozen 7za e -y -bso0 -o"$stage/engine/standard" "$(fetch "$librime_url" "$librime_sha")" \
  dist/lib/rime.dll)

if [ -z "${RIME_DLL_LUAJIT:-}" ]; then
  run=$(gh run list -R "$repo" -w windows-librime-luajit.yml -b main -s success -L 1 --json databaseId -q '.[0].databaseId')
  [ -n "$run" ] || { echo "no successful run of windows-librime-luajit.yml; set RIME_DLL_LUAJIT" >&2; exit 1; }
  rm -rf "$cache/luajit-$run.part"
  [ -f "$cache/luajit-$run/rime.dll" ] || { gh run download "$run" -R "$repo" -n librime-luajit-windows-x64 \
    -D "$cache/luajit-$run.part" && mv "$cache/luajit-$run.part" "$cache/luajit-$run"; }
  RIME_DLL_LUAJIT=$cache/luajit-$run/rime.dll
fi
grep -q LuaJIT "$RIME_DLL_LUAJIT" || { echo "$RIME_DLL_LUAJIT does not carry LuaJIT" >&2; exit 1; }
cp "$RIME_DLL_LUAJIT" "$stage/engine/large/rime.dll"

cp -r "$DATA/rime" "$DATA/models" "$stage/"
cp "$root/themes/weasel/plime_weasel.yaml" "$stage/rime/"
if grep -q '^__patch:' "$stage/rime/weasel.yaml"; then echo "weasel.yaml has a __patch already" >&2; exit 1; fi
printf '\n__patch:\n  - plime_weasel:/patch\n  - weasel.custom:/patch?\n' >> "$stage/rime/weasel.yaml"
{
  echo '!macro PlimeEntries M'
  for f in "$stage/rime"/*; do
    n=$(basename "$f")
    if [ "$n" = opencc ]; then
      for g in "$f"/*; do echo "  !insertmacro \${M} \"opencc\\$(basename "$g")\" file"; done
    elif [ -d "$f" ]; then
      echo "  !insertmacro \${M} \"$n\" dir"
    else
      echo "  !insertmacro \${M} \"$n\" file"
    fi
  done
  echo "  !insertmacro \${M} \"pinyinlm.safetensors\" file"
  echo '!macroend'
} > "$stage/entries.nsh"

# VIProductVersion takes four numbers
v4=$(echo "$VERSION" | sed 's/[^0-9.].*//' | awk -F. '{printf "%d.%d.%d.%d", $1, $2, $3, $4}')
exe=$out/plime-$VERSION-windows-x64.exe
(cd "$here" && pixi run --frozen makensis -V2 -INPUTCHARSET UTF8 -DSTAGE="$stage" -DVERSION="$VERSION" \
  -DVERSION4="$v4" -DOUTFILE="$exe" installer.nsi)
rm -rf "$stage"
ls -l "$exe"

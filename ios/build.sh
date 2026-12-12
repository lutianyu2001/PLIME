#!/usr/bin/env bash
# ios/build.sh: PLIME's iOS app, plime-<VERSION>-ios.ipa, unsigned: fcitx5-ios with its Rime keyboard alone, rime-ice
# with PinyinLM, and the Standard model.
#
# usage (on an Apple silicon Mac, from a checkout of this repository): ios/build.sh <DATA_DIR> <WORK_DIR>
#   <DATA_DIR>  what data/build.sh wrote (rime/, models/)
#   <WORK_DIR>  sources, downloads and build output; the app is written to <WORK_DIR>/out/
# Needs Xcode 27 with the iOS SDK, and pixi, which brings the other tools (ios/pixi.toml).
#
# Steps:
#   1. fcitx5-ios at the commit below with its submodules, into <WORK_DIR>/fcitx5-ios; then reset to it, given its own
#      patches (scripts/patch.sh), patches/*.patch, the files of overlay/ and the Chinese texts of strings.tsv.
#   2. The libraries fcitx5-ios is built with, into fcitx5-ios/cache. They come from rolling releases
#      (fcitx5-prebuilder, fcitx5-plugins, fcitx5-macos), which keep no older files: each is checked against
#      ios/SHA256SUMS, and one that has changed stops the build.
#   3. The Rime data with the model, deployed here by librime's own rime_deployer (1.18.0) into rime-data/build. The
#      keyboard never deploys (iOS leaves it too little memory), and installed without an App Group it cannot reach
#      what the app deploys; librime takes the deployed files from the shared data as they are.
#   4. The build, and the app packed as an IPA.
#
# Environment:
#   VERSION     the app's version (default 0.1.0)
#   BUNDLE_ID   its identifier (default io.github.lutianyu2001.plime); the App Group is group.<BUNDLE_ID>
#   JOBS        build jobs (default: the number of cores)
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
[ $# -eq 2 ] || { echo "usage: $0 <DATA_DIR> <WORK_DIR>" >&2; exit 2; }
if [ -z "${PLIME_IOS_PIXI:-}" ]; then
  PLIME_IOS_PIXI=1 exec pixi run --manifest-path "$here/pixi.toml" bash "$here/build.sh" "$@"
fi
data=$(cd "$1" && pwd)
mkdir -p "$2"
work=$(cd "$2" && pwd)
for f in "$data/rime/plime.yaml" "$data/models/standard/pinyinlm.safetensors"; do
  [ -f "$f" ] || { echo "$f is missing: run data/build.sh <DATA_DIR> first" >&2; exit 1; }
done

VERSION=${VERSION:-0.1.0}
BUNDLE_ID=${BUNDLE_ID:-io.github.lutianyu2001.plime}
JOBS=${JOBS:-$(sysctl -n hw.ncpu)}
commit=ba5f5a5
contrib=https://github.com/fcitx-contrib
src=$work/fcitx5-ios
build=build/OS64

# 1. the source
if [ ! -d "$src/.git" ]; then
  git clone -q "$contrib/fcitx5-ios.git" "$src"
fi
cd "$src"
git checkout -q -f "$commit"
git clean -qfd
git submodule update -q --init --recursive --jobs 8
git submodule foreach -q --recursive 'git checkout -q -f . && git clean -qfd'
./scripts/patch.sh
git apply "$here/patches/0001-plime-keyboard.patch"
for p in "$here"/patches/*-rime-*.patch; do patch -s -p1 < "$p"; done # in a submodule, where git apply stops
cp -R "$here/overlay/." ./
python3 - "$here/strings.tsv" <<'PY'
import sys

# The files are UTF-16; the build keeps the texts of the keys that the code uses.
for line in open(sys.argv[1], encoding="utf-8").read().splitlines()[1:]:
    name, key, value = line.split("\t")
    path = f"assets/SwiftTranslations/{name}/zh-Hans.lproj/Localizable.strings"
    key = key.replace('"', '\\"')
    with open(path, encoding="utf-16") as f:
        text = f.read()
    with open(path, "w", encoding="utf-16") as f:
        f.write(f'{text.rstrip()}\n"{key}" = "{value}";\n')
PY
sed -i '' "s/project(fcitx5-ios VERSION [0-9.]*/project(fcitx5-ios VERSION $VERSION/" CMakeLists.txt
sed -i '' "s/group\.io\.github\.lutianyu2001\.plime/group.$BUNDLE_ID/" common/util.swift assets/*.entitlements

# 2. the libraries
mkdir -p cache
while read -r sum name; do
  case $name in
    rime-1.18.0-*) url=https://github.com/rime/librime/releases/download/1.18.0 ;;
    Fcitx5-arm64.*) url=$contrib/fcitx5-macos/releases/download/latest ;;
    *-any.*) url=$contrib/fcitx5-plugins/releases/download/macos-latest ;;
    *) url=$contrib/fcitx5-prebuilder/releases/download/ios ;;
  esac
  if [ ! -f "cache/$name" ]; then
    curl --retry 3 -fsSL -o "cache/$name.part" "$url/$name"
    mv "cache/$name.part" "cache/$name"
  fi
  if ! echo "$sum  cache/$name" | shasum -a 256 -c --status; then
    echo "cache/$name is not the file named in ios/SHA256SUMS" >&2
    exit 1
  fi
done < <(grep -v '^#' "$here/SHA256SUMS")
rm -rf "$build"
./scripts/install-deps.sh OS64

# 3. the data
rime=$build/usr/share/rime-data
cp "$rime/fcitx5.yaml" "$work/fcitx5.yaml"
rm -rf "$rime"
mkdir -p "$rime/opencc"
cp "$work/fcitx5.yaml" "$rime/"
cp "$build"/usr/share/opencc/* "$rime/opencc/"
cp -R "$data/rime/." "$rime/"
cp "$data/models/standard/pinyinlm.safetensors" "$rime/"
rm -rf "$work/librime" "$work/rime-user"
mkdir -p "$work/librime" "$work/rime-user"
tar xf cache/rime-1.18.0-macOS-universal.tar.bz2 -C "$work/librime"
DYLD_LIBRARY_PATH=$work/librime/dist/lib "$work/librime/dist/bin/rime_deployer" --build "$work/rime-user" \
  "$PWD/$rime" "$PWD/$rime/build" > "$work/deploy.log" 2>&1
for f in default.yaml rime_ice.schema.yaml rime_ice.table.bin rime_ice.prism.bin rime_ice.reverse.bin; do
  [ -s "$rime/build/$f" ] || { echo "rime_deployer wrote no $f: see $work/deploy.log" >&2; exit 1; }
done

# 4. the app
cmake -B "$build" -G Ninja -DCMAKE_BUILD_TYPE=Release -DPLATFORM=OS64 -DBUNDLE_IDENTIFIER="$BUNDLE_ID" \
  -DCHINESE_ADDONS=OFF -DHALLELUJAH=OFF -DMOZC=OFF
cmake --build "$build" -j "$JOBS"
app=$build/src/Fcitx5.app
cmp "$app/PlugIns/Rime.appex/share/rime-data/build/rime_ice.table.bin" "$rime/build/rime_ice.table.bin"
out=$work/out/plime-$VERSION-ios.ipa
rm -rf "$work/Payload" "$out"
mkdir -p "$work/Payload" "$work/out"
cp -R "$app" "$work/Payload/"
(cd "$work" && zip -qry -X "$out" Payload)
rm -rf "$work/Payload"
echo "wrote $out"

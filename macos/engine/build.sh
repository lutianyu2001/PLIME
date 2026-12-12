#!/usr/bin/env bash
# macos/engine/build.sh: the engine of the Large model, Fcitx5 for macOS's Rime plugin with librime-lua built
# against LuaJIT instead of Lua 5.4.
#
# usage (on a Mac with Xcode or its command line tools):
#   pixi run --manifest-path macos/engine/pixi.toml bash macos/engine/build.sh <arm64|x86_64> <WORK_DIR>
# Writes <WORK_DIR>/out/rime-jit-<arch>.tar.bz2: the stock plugin of the same release (rime-<arch>.tar.bz2 of
# fcitx5-plugins macos-<version>) with its lib/fcitx5/librime.so replaced. Either architecture builds on either
# kind of Mac.
#
# The stock plugin links librime statically, with librime-lua, octagram, predict and qjs merged in, and Lua 5.4 in
# librime-lua. This rebuilds the same thing from the same sources and libraries, the way fcitx-contrib's
# own scripts do (fcitx5-prebuilder's scripts/librime.py, fcitx5-plugins' CMakeLists.txt and its debug workflow),
# changing only the Lua: LuaJIT's headers and static library stand where Lua's were (usr/include/lua,
# usr/lib/liblua.a), so librime-lua compiles against LuaJIT and the plugin links it. versions.sh pins every source.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
. "$here/../versions.sh"
[ $# -eq 2 ] || { echo "usage: $0 <arm64|x86_64> <WORK_DIR>" >&2; exit 2; }
arch=$1
case $arch in arm64|x86_64) ;; *) echo "arch must be arm64 or x86_64" >&2; exit 2 ;; esac
mkdir -p "$2"
work=$(cd "$2" && pwd)
cache=$work/cache
W=$work/$arch # everything of this architecture
usr=$W/usr    # the libraries and headers librime and the plugin build against
host=$(uname -m)
macos_min=13.3 # fcitx-contrib's deployment target
jobs=${JOBS:-$(sysctl -n hw.ncpu)} # parallel jobs; JOBS caps them
log() { echo "== $(date +%T) $*"; }

clone() { # clone <URL> <DIR> <COMMIT>
  if [ ! -d "$2/.git" ]; then
    git clone -q --filter=blob:none --no-checkout "$1" "$2"
  fi
  git -C "$2" checkout -q --force "$3"
}

rm -rf "$W"
mkdir -p "$usr/include/lua" "$usr/lib" "$work/out"

log "sources"
clone https://github.com/LuaJIT/LuaJIT "$work/src/LuaJIT" "$LUAJIT_COMMIT"
clone https://github.com/fcitx-contrib/fcitx5-prebuilder "$W/prebuilder" "$PREBUILDER_COMMIT"
git -C "$W/prebuilder" submodule update -q --init --filter=blob:none librime librime-lua librime-octagram \
  librime-predict
git -C "$W/prebuilder" submodule update -q --init --recursive --filter=blob:none librime-qjs
clone https://github.com/fcitx-contrib/fcitx5-plugins "$W/plugins" "$PLUGINS_COMMIT"
git -C "$W/plugins" submodule update -q --init --filter=blob:none fcitx5-rime

log "libraries from fcitx5-prebuilder's release"
for dep in boost glog leveldb marisa opencc yaml-cpp; do
  tar xjf "$(fetch "$PREBUILDER_URL/$dep-$arch.tar.bz2" "$cache")" -C "$usr"
done

log "LuaJIT $LUAJIT_COMMIT"
lj=$W/LuaJIT
cp -R "$work/src/LuaJIT" "$lj"
make -C "$lj" -j"$jobs" amalg BUILDMODE=static MACOSX_DEPLOYMENT_TARGET=$macos_min \
  HOST_CC="clang -arch $host" TARGET_FLAGS="-arch $arch" > "$W/luajit.log" 2>&1 \
  || { tail -30 "$W/luajit.log"; exit 1; }
cp "$lj"/src/{lua.h,luaconf.h,lualib.h,lauxlib.h,lua.hpp,luajit.h} "$usr/include/lua"
cp "$lj/src/libluajit.a" "$usr/lib/liblua.a"
lipo -info "$usr/lib/liblua.a"

log "librime, as fcitx5-prebuilder's scripts/librime.py builds it"
pb=$W/prebuilder
for p in librime librime-lua librime-qjs; do git -C "$pb/$p" apply "$pb/patches/$p.patch"; done
for p in lua octagram predict qjs; do ln -s "../../librime-$p" "$pb/librime/plugins/$p"; done
flags="-ffile-prefix-map=$pb/librime=. -DBOOST_DISABLE_CURRENT_LOCATION"
cmake -B "$W/librime-build" -G Ninja -S "$pb/librime" \
  -DBUILD_SHARED_LIBS=OFF -DBUILD_TESTING=OFF -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=/usr \
  -DCMAKE_FIND_ROOT_PATH="$usr" -DCMAKE_OSX_DEPLOYMENT_TARGET=$macos_min -DCMAKE_OSX_ARCHITECTURES="$arch" \
  -DCMAKE_C_FLAGS="$flags" -DCMAKE_CXX_FLAGS="$flags" \
  -DBUILD_TOOLS=OFF -DBUILD_TEST=OFF -DBUILD_MERGED_PLUGINS=ON -DENABLE_EXTERNAL_PLUGINS=OFF \
  -DLUA_INCLUDE_DIR="$usr/include/lua" -DLUA_TARGET="$usr/lib/liblua.a" > "$W/librime-cmake.log" 2>&1 \
  || { tail -40 "$W/librime-cmake.log"; exit 1; }
cmake --build "$W/librime-build" -j "$jobs" > "$W/librime-build.log" 2>&1 || { tail -40 "$W/librime-build.log"; exit 1; }
DESTDIR="$W/librime-dest" cmake --install "$W/librime-build" > /dev/null
cp "$pb/librime-qjs/build/libqjs.a" "$W/librime-dest/usr/lib"
strip -x "$W/librime-dest/usr/lib"/*.a
cp -R "$W/librime-dest/usr/." "$usr/"

log "Fcitx5 for macOS $FCITX5_MACOS, its libraries and headers"
f5=$W/fcitx5
mkdir -p "$f5"
tar xjf "$(fetch "$FCITX5_URL/Fcitx5-$arch.tar.bz2" "$cache")" -C "$f5"
tar xjf "$(fetch "$FCITX5_URL/Fcitx5-$arch-dev.tar.bz2" "$cache")" -C "$f5"
contents=$f5/Fcitx5.app/Contents
# Its CMake files name the installed path; here they are read from where they were unpacked.
grep -rl '/Library/Input Methods/Fcitx5.app/Contents' "$contents/lib/cmake" | while read -r f; do
  sed -i '' "s|/Library/Input Methods/Fcitx5.app/Contents|$contents|g" "$f"
done

log "the rime plugin, as fcitx5-plugins' debug workflow builds it"
pl=$W/plugins
git -C "$pl/fcitx5-rime" apply "$pl/patches/rime.log.patch"
# The plugin is found in, and linked against, the unpacked Fcitx5 above; its rpath stays the installed path.
n=$(grep -c '^        "\${APP_CONTENTS_PATH}"$' "$pl/CMakeLists.txt")
[ "$n" = 1 ] || { echo "fcitx5-plugins' CMakeLists.txt has changed: $n lines to rewrite" >&2; exit 1; }
sed -i '' 's|^        "\${APP_CONTENTS_PATH}"$|        "${PLIME_FCITX5_CONTENTS}"|' "$pl/CMakeLists.txt"
mkdir -p "$W/plugins-build"
ln -s "$usr" "$W/plugins-build/usr" # the project looks for its libraries in <binary dir>/usr
off=""
for p in ANTHY BAMBOO CHEWING CHINESE_ADDONS CSKK HALLELUJAH HANGUL JYUTPING KEYMAN KKC M17N MCBOPOMOFO MOZC SAYURA \
  SKK TABLE_EXTRA THAI UNIKEY ZHUYIN; do off="$off -D$p=OFF"; done
# shellcheck disable=SC2086
cmake -B "$W/plugins-build" -G Ninja -S "$pl" -DCMAKE_BUILD_TYPE=Release -DCMAKE_OSX_ARCHITECTURES=$arch \
  -DPLIME_FCITX5_CONTENTS="$contents" -DCMAKE_BUILD_WITH_INSTALL_RPATH=ON $off > "$W/plugin-cmake.log" 2>&1 \
  || { tail -40 "$W/plugin-cmake.log"; exit 1; }
cmake --build "$W/plugins-build" -j "$jobs" --target rime > "$W/plugin-build.log" 2>&1 \
  || { tail -40 "$W/plugin-build.log"; exit 1; }

log "package"
so=$W/plugins-build/bin/librime.so
strip -x "$so"
[ "$(strings "$so" | grep -c '^LuaJIT 2\.1')" -gt 0 ] || { echo "librime.so carries no LuaJIT" >&2; exit 1; }
pkg=$W/pkg
mkdir -p "$pkg"
tar xjf "$(fetch "$PLUGINS_URL/rime-$arch.tar.bz2" "$cache")" -C "$pkg"
cp "$so" "$pkg/lib/fcitx5/librime.so"
out=$work/out/rime-jit-$arch.tar.bz2
(cd "$pkg" && tar cjf "$out" --no-xattrs ./*)
lipo -info "$so"
otool -L "$so" | sed 1d
otool -l "$so" | grep -A2 LC_RPATH | grep path
log "built $out"

#!/usr/bin/env bash
# android/build-rime-luajit.sh: librime with librime-lua built against LuaJIT, for arm64-v8a, as static libraries for
# the Rime addon of the Large variant.
#
# usage: android/build-rime-luajit.sh <WORK_DIR> <PREBUILT_DIR> <OUT_DIR>
#   WORK_DIR      where the sources are cloned and built
#   PREBUILT_DIR  fcitx5-android's prebuilt libraries (lib/fcitx5/src/main/cpp/prebuilt in its checkout): boost, glog,
#                 yaml-cpp, leveldb, marisa and opencc are linked from there, as fcitx5-android's own librime is
#   OUT_DIR       receives lib/librime.a, lib/libluajit-5.1.a and include/
#
# librime, librime-lua, librime-octagram and librime-predict are the commits fcitx5-android's prebuilder pinned for
# the prebuilt librime of fcitx5-android 0.1.3, with the prebuilder's patches, so that the Standard and Large
# variants run the same Rime and differ only in the Lua under librime-lua. LuaJIT is the v2.1 branch at a fixed commit.
#
# Environment: NDK (default ~/Android/Sdk/ndk/28.0.13004108, the NDK of fcitx5-android 0.1.3), CMAKE_DIR (default
# ~/Android/Sdk/cmake/3.31.6), JOBS (default 16).
set -euo pipefail
[ $# -eq 3 ] || { echo "usage: $0 <WORK_DIR> <PREBUILT_DIR> <OUT_DIR>" >&2; exit 2; }
work=$(mkdir -p "$1" && cd "$1" && pwd)
prebuilt=$(cd "$2" && pwd)
mkdir -p "$3"; out=$(cd "$3" && pwd)

prebuilder_commit=eb156443de3b387089e51f9bd19df4e3ddce1732 # prebuilder of fcitx5-android 0.1.3's prebuilt
librime_commit=de4700e9f6b75b109910613df907965e3cbe0567     # librime 1.16.1
librime_lua_commit=68f9c364a2d25a04c7d4794981d7c796b05ab627
librime_octagram_commit=dfcc15115788c828d9dd7b4bff68067d3ce2ffb8
librime_predict_commit=920bd41ebf6f9bf6855d14fbe80212e54e749791
luajit_commit=b82d612fe6d4d9901e63cb9fb9d7ddd201b03180      # LuaJIT v2.1 of 2026-11-28

NDK=${NDK:-$HOME/Android/Sdk/ndk/28.0.13004108}
CMAKE_DIR=${CMAKE_DIR:-$HOME/Android/Sdk/cmake/3.31.6}
JOBS=${JOBS:-16}
API=23 # fcitx5-android's minSdk, the platform its prebuilt libraries are built for
bin=$NDK/toolchains/llvm/prebuilt/linux-x86_64/bin
cmake=$CMAKE_DIR/bin/cmake
ninja=$CMAKE_DIR/bin/ninja
[ -x "$bin/aarch64-linux-android$API-clang" ] || { echo "no NDK at $NDK" >&2; exit 1; }
[ -x "$cmake" ] || { echo "no CMake at $CMAKE_DIR" >&2; exit 1; }

# fetch <url> <dir> <commit>: a checkout of exactly that commit
fetch() {
  if [ ! -d "$work/$2/.git" ]; then
    git init -q "$work/$2"
    git -C "$work/$2" remote add origin "$1"
  fi
  if ! git -C "$work/$2" cat-file -e "$3^{commit}" 2>/dev/null; then
    git -C "$work/$2" fetch -q --depth 1 origin "$3"
  fi
  git -C "$work/$2" checkout -q -f "$3"
  git -C "$work/$2" clean -q -fdx
}
fetch https://github.com/fcitx5-android/prebuilder.git prebuilder $prebuilder_commit
fetch https://github.com/rime/librime.git librime $librime_commit
fetch https://github.com/hchunhui/librime-lua.git librime-lua $librime_lua_commit
fetch https://github.com/lotem/librime-octagram.git librime-octagram $librime_octagram_commit
fetch https://github.com/rime/librime-predict.git librime-predict $librime_predict_commit
fetch https://github.com/LuaJIT/LuaJIT.git LuaJIT $luajit_commit
patches=$work/prebuilder/patches

# LuaJIT, cross-compiled as LuaJIT's own docs say for the NDK; GC64 is the default on arm64
make -s -C "$work/LuaJIT" clean >/dev/null
make -s -C "$work/LuaJIT" -j"$JOBS" amalg BUILDMODE=static HOST_CC="cc" CROSS="$bin/llvm-" \
  STATIC_CC="$bin/aarch64-linux-android$API-clang" DYNAMIC_CC="$bin/aarch64-linux-android$API-clang -fPIC" \
  TARGET_LD="$bin/aarch64-linux-android$API-clang" TARGET_AR="$bin/llvm-ar rcus" TARGET_STRIP="$bin/llvm-strip" \
  TARGET_CFLAGS="-fPIC -O2" TARGET_SYS=Linux
rm -rf "$out"; mkdir -p "$out/lib" "$out/include/luajit-2.1" "$out/cmake"
cp "$work/LuaJIT/src/libluajit.a" "$out/lib/libluajit-5.1.a"
cp "$work/LuaJIT/src/"{lua.h,lualib.h,lauxlib.h,luaconf.h,lua.hpp,luajit.h} "$out/include/luajit-2.1/"
# what the prebuilder's librime-lua patch looks for (find_package(Lua CONFIG))
cat > "$out/cmake/LuaConfig.cmake" <<EOF
set(LUA_LIBRARY "$out/lib/libluajit-5.1.a")
set(LUA_INCLUDE_DIR "$out/include/luajit-2.1")
EOF

# librime with its plugins merged in, as the prebuilder sets it up
for p in lua octagram predict; do
  rm -rf "$work/librime/plugins/$p"
  ln -s "$work/librime-$p" "$work/librime/plugins/$p"
done
git -C "$work/librime-lua" apply "$patches/librime-lua.patch"
git -C "$work/librime-octagram" apply "$patches/librime-octagram.patch"
git -C "$work/librime-predict" apply "$patches/librime-predict.patch"
git -C "$work/librime" apply "$patches/librime.patch"
roots=""
for d in boost glog yaml-cpp leveldb marisa opencc; do roots="$roots;$prebuilt/$d/arm64-v8a"; done
rm -rf "$work/build-librime"
"$cmake" -S "$work/librime" -B "$work/build-librime" -G Ninja -DCMAKE_MAKE_PROGRAM="$ninja" \
  -DCMAKE_TOOLCHAIN_FILE="$NDK/build/cmake/android.toolchain.cmake" -DANDROID_ABI=arm64-v8a \
  -DANDROID_PLATFORM=$API -DANDROID_STL=c++_shared -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_INSTALL_PREFIX="$out" -DBUILD_SHARED_LIBS=OFF -DBUILD_STATIC=ON -DBUILD_TEST=OFF -DBUILD_TOOLS=OFF \
  -DALSO_LOG_TO_STDERR=ON -DCMAKE_FIND_ROOT_PATH="${roots#;};$out" -DLua_DIR="$out/cmake"
"$cmake" --build "$work/build-librime" -j"$JOBS"
"$cmake" --install "$work/build-librime"
# the Lua the library was built against: luajit's API (lua_newstate is a LuaJIT export), not Lua 5.4's
if "$bin/llvm-nm" "$out/lib/librime.a" 2>/dev/null | grep -q ' U lua_setiuservalue'; then
  echo "librime.a refers to Lua 5.4's API: not built against LuaJIT" >&2; exit 1
fi
echo "built $out/lib/librime.a against LuaJIT $luajit_commit"

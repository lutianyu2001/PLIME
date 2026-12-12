#!/bin/bash
# Builds librime-lua against LuaJIT for the librime this system has installed, from the librime-lua source in
# <SRC_DIR>. librime-lua uses librime's C++ headers: the system's own (librime-dev, librime-devel) where the
# distribution ships them, otherwise those of librime's release of the installed version (Arch's librime installs
# only the C API's headers), fetched from GitHub. Writes <OUT_SO>.
# usage: build.sh <SRC_DIR> <OUT_SO>
set -euo pipefail
src=$1 out=$2
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

inc=$(pkg-config --variable=includedir rime 2>/dev/null || echo /usr/include)
libdir=$(pkg-config --variable=libdir rime 2>/dev/null || echo /usr/lib)
cflags="-O2 -fPIC -DNDEBUG $(pkg-config --cflags luajit)"
libs="$(pkg-config --libs luajit) -L$libdir -lrime"
lib=$(readlink -f "$libdir/librime.so.1")
if [ -f "$inc/rime/common.h" ]; then
  hdr=$inc/rime
else
  version=$(pkg-config --modversion rime)
  echo "fetching librime $version's headers"
  mkdir "$work/librime"
  curl -fsSL "https://github.com/rime/librime/archive/refs/tags/$version.tar.gz" |
    tar -xz --strip-components=1 -C "$work/librime"
  # build_config.h as the distribution's build made it: logging on when the library logs, plugins external
  mkdir -p "$work/config/rime"
  log=
  if readelf -d "$lib" | grep -q 'libglog' || nm -D --defined-only "$lib" | grep -q LogMessage; then
    log='#define RIME_ENABLE_LOGGING'
  fi
  printf '%s\n' '#ifndef RIME_BUILD_CONFIG_H_' '#define RIME_BUILD_CONFIG_H_' "$log" \
    '#define RIME_PLUGINS_DIR "rime-plugins"' '#endif' > "$work/config/rime/build_config.h"
  cflags="$cflags -I$work/config -I$work/librime/src -I$work/librime/include"
  hdr=$work/librime/src/rime
fi
# librime before 1.17 logs through glog, from its headers
if readelf -d "$lib" | grep -q 'libglog' && grep -qs glog "$hdr/common.h"; then
  # glog 0.7 wants its consumers to say how they link it; older glog ignores the macro
  cflags="$cflags -DGLOG_USE_GLOG_EXPORT $(pkg-config --cflags libglog 2>/dev/null || true)"
  libs="$libs $(pkg-config --libs libglog 2>/dev/null || echo -lglog)"
fi
cflags="$cflags $(pkg-config --cflags opencc)"
libs="$libs $(pkg-config --libs opencc)"

objs=() pids=()
for f in "$src"/src/lib/*.c; do
  o=$work/$(basename "$f" .c).c.o
  gcc $cflags -c "$f" -o "$o"
  objs+=("$o")
done
for f in "$src"/src/*.cc "$src"/src/lib/*.cc; do
  o=$work/$(basename "$f" .cc).o
  g++ -std=c++17 $cflags -c "$f" -o "$o" &
  pids+=($!) objs+=("$o")
done
for p in "${pids[@]}"; do wait "$p"; done
g++ -shared -o "$out.tmp" "${objs[@]}" $libs -Wl,--no-undefined
mv -f "$out.tmp" "$out"
echo "built $out against librime $(pkg-config --modversion rime) and LuaJIT $(pkg-config --modversion luajit)"

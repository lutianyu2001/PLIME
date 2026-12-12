#!/bin/bash
# Makes PLIME's Linux installer: one self-extracting file, dist/plime-<VERSION>-linux.run. It holds no binaries
# (the packages come from the distribution, the LuaJIT plugin is built on the user's machine), so it is the same
# file for every processor.
#
# usage: linux/build.sh [<DATA_DIR>]
#   <DATA_DIR>  what data/build.sh wrote (default build/data; built first when missing)
# Env: VERSION  the installer's version (default 0.1.0); OUT_DIR  where it goes (default dist)
#
# The file is a shell script followed by a gzip'd tar of linux/payload/ (install.sh, plugin/), the Rime data
# (rime/), both models (models/), the fcitx5 themes (themes/) and librime-lua's source at the commit below
# (plugin/librime-lua/). Running it unpacks into a temporary directory and runs install.sh with its arguments.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
root=$(dirname "$here")
data=${1:-$root/build/data}
VERSION=${VERSION:-0.1.0}
# librime-lua as Arch builds its librime 1.18.0 with, and as PinyinLM's LuaJIT timings ran it
lua_commit=6da5d6cedb853380ed1b5b9b6979cb1a9c028353

[ -f "$data/SHA256SUMS" ] || "$root/data/build.sh" "$data"
(cd "$data" && sha256sum --quiet -c SHA256SUMS)

stage=$root/build/linux/stage
cache=$root/build/cache
rm -rf "$stage"
out_dir=${OUT_DIR:-$root/dist}
mkdir -p "$stage" "$cache" "$out_dir"
cp -r "$here/payload/." "$stage/"
printf '%s\n' "$VERSION" > "$stage/VERSION"
cp -r "$data/rime" "$data/models" "$stage/"
mkdir -p "$stage/themes"
cp -r "$root/themes/fcitx5-linux/." "$stage/themes/"
tarball=$cache/librime-lua-$lua_commit.tar.gz
[ -f "$tarball" ] || curl -fsSL -o "$tarball" "https://github.com/hchunhui/librime-lua/archive/$lua_commit.tar.gz"
mkdir -p "$stage/plugin/librime-lua"
tar -xzf "$tarball" --strip-components=1 -C "$stage/plugin/librime-lua"
printf '%s\n' "$lua_commit" > "$stage/plugin/librime-lua/COMMIT"
# the model files carry mode 0600 from where they were built; the installed copies are the user's anyway
chmod -R u+rwX,go+rX "$stage"

out=$out_dir/plime-$VERSION-linux.run
{
  cat <<'EOF'
#!/bin/sh
# PLIME's installer for Linux: rime-ice with PinyinLM on fcitx5-rime. Run it as yourself: sh <THIS FILE>
# Options: --model standard|large, --yes, --uninstall (install.sh --help lists them all).
set -e
# opened from a file manager: run in a terminal, which the questions and sudo need
if [ ! -t 0 ] && [ -z "${PLIME_IN_TERMINAL:-}" ] && [ -n "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ]; then
  for t in x-terminal-emulator gnome-terminal kgx konsole xfce4-terminal xterm; do
    command -v "$t" >/dev/null || continue
    export PLIME_IN_TERMINAL=1
    case $t in
      gnome-terminal|kgx) exec "$t" -- sh "$0" "$@" ;;
      *) exec "$t" -e sh "$0" "$@" ;;
    esac
  done
fi
dir=$(mktemp -d "${TMPDIR:-/tmp}/plime.XXXXXX")
trap 'rm -rf "$dir"' EXIT INT TERM
echo "Unpacking..."
line=$(awk '/^__PAYLOAD__$/ { print NR + 1; exit }' "$0")
tail -n +"$line" "$0" | tar -xz -C "$dir"
status=0
bash "$dir/install.sh" "$@" || status=$?
if [ -n "${PLIME_IN_TERMINAL:-}" ]; then printf '\nPress Enter to close.'; read -r _ || true; fi
exit $status
__PAYLOAD__
EOF
  tar -C "$stage" --owner=0 --group=0 --sort=name -cf - . | gzip -6
} > "$out.tmp"
chmod +x "$out.tmp"
mv -f "$out.tmp" "$out"
echo "built $out ($(du -h "$out" | cut -f1))"

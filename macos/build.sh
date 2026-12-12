#!/usr/bin/env bash
# macos/build.sh: PLIME's macOS package, plime-<VERSION>-macos.pkg, for Apple silicon and Intel Macs.
#
# usage (on a Mac, from a checkout of this repository): macos/build.sh <DATA_DIR> <WORK_DIR>
#   <DATA_DIR>  what data/build.sh wrote (rime/, models/)
#   <WORK_DIR>  downloads and build output; the package is written to <WORK_DIR>/out/
# Needs Xcode or its command line tools (swiftc, pkgbuild, productbuild) and pixi, which the Large model's engine
# (engine/build.sh) is built with when <WORK_DIR>/out/rime-jit-<arch>.tar.bz2 is missing.
#
# The package holds one component that puts everything under /Library/Application Support/PLIME, and two without
# a payload, one a model, whose postinstall runs setup.sh with that model; the installer's Installation Type page
# offers them as a choice of one.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
root=$(dirname "$here")
. "$here/versions.sh"
. "$here/sign.sh"
[ $# -eq 2 ] || { echo "usage: $0 <DATA_DIR> <WORK_DIR>" >&2; exit 2; }
data=$(cd "$1" && pwd)
mkdir -p "$2"
work=$(cd "$2" && pwd)
cache=$work/cache
out=$work/out
mkdir -p "$out"
for f in "$data/rime/plime.yaml" "$data/models/standard/pinyinlm.safetensors" \
  "$data/models/large/pinyinlm.safetensors"; do
  [ -f "$f" ] || { echo "$f is missing: run data/build.sh <DATA_DIR> first" >&2; exit 1; }
done

for arch in arm64 x86_64; do
  if [ ! -f "$out/rime-jit-$arch.tar.bz2" ]; then
    pixi run --manifest-path "$here/engine/pixi.toml" bash "$here/engine/build.sh" "$arch" "$work"
  fi
done

stage=$work/pkgroot
share="$stage/Library/Application Support/PLIME"
rm -rf "$stage" "$work/pkgs" "$work/resources"
mkdir -p "$share"/{fcitx5,plugins,models/standard,models/large,theme,config,bin} "$work/pkgs"

for arch in arm64 x86_64; do
  signed_app "$(fetch "$FCITX5_URL/Fcitx5-$arch.tar.bz2" "$cache")" "$share/fcitx5/Fcitx5-$arch" \
    "$here/fcitx5.entitlements" "$work/sign"
  signed_plugin "$(fetch "$PLUGINS_URL/rime-$arch.tar.bz2" "$cache")" "$share/plugins/rime-$arch.tar.bz2" "$work/sign"
  signed_plugin "$out/rime-jit-$arch.tar.bz2" "$share/plugins/rime-jit-$arch.tar.bz2" "$work/sign"
done
cp "$(fetch "$PLUGINS_URL/rime-any.tar.bz2" "$cache")" "$share/plugins/"
cp -R "$data/rime" "$share/rime"
cp "$data/models/standard/pinyinlm.safetensors" "$share/models/standard/"
cp "$data/models/large/pinyinlm.safetensors" "$share/models/large/"
cp "$root/themes/fcitx5-macos/win11.conf" "$share/theme/"
cp "$here/pkg/config/profile" "$here/pkg/config/config" "$share/config/"
cp "$here/pkg/setup.sh" "$share/setup.sh"
chmod 755 "$share/setup.sh"
for tool in register_im enable_im; do
  for arch in arm64 x86_64; do
    swiftc -O -target "$arch-apple-macos13.3" -o "$work/$tool-$arch" "$here/im/$tool.swift"
  done
  lipo -create -output "$share/bin/$tool" "$work/$tool-arm64" "$work/$tool-x86_64"
done
# macOS names the program in its dialog that asks to enable the input source, so the enabler is installed as PLIME
mv "$share/bin/enable_im" "$share/bin/PLIME"
printf '%s\n' "$PLIME_VERSION" > "$share/VERSION"
xattr -rc "$stage"
sign --identifier org.plime.enable-im "$share/bin/PLIME"
sign --identifier org.plime.register-im "$share/bin/register_im"
chmod -R u=rwX,go=rX "$stage" # readable by everyone, whatever modes the inputs had

pkgbuild --quiet --root "$stage" --identifier org.plime.pkg.core --version "$PLIME_VERSION" --install-location / \
  "$work/pkgs/core.pkg"
for model in standard large; do
  scripts=$work/scripts-$model
  rm -rf "$scripts"
  mkdir -p "$scripts"
  printf '#!/bin/bash\nexec "/Library/Application Support/PLIME/setup.sh" %s\n' "$model" > "$scripts/postinstall"
  chmod 755 "$scripts/postinstall"
  pkgbuild --quiet --nopayload --scripts "$scripts" --identifier "org.plime.pkg.$model" --version "$PLIME_VERSION" \
    "$work/pkgs/$model.pkg"
done

res=$work/resources
cp -R "$here/pkg/resources" "$res"
cp "$root/LICENSE" "$res/LICENSE.txt"
sed "s/@VERSION@/$PLIME_VERSION/g" "$here/pkg/distribution.xml" > "$work/distribution.xml"
pkg=$out/plime-$PLIME_VERSION-macos.pkg
signing=()
[ -z "$SIGN_PKG" ] || signing=(--sign "$SIGN_PKG" --timestamp)
productbuild --quiet --distribution "$work/distribution.xml" --resources "$res" --package-path "$work/pkgs" \
  ${signing[@]+"${signing[@]}"} "$pkg"
[ -z "$NOTARY_PROFILE" ] || notarize "$pkg"
ls -l "$pkg"
shasum -a 256 "$pkg"

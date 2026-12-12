#!/usr/bin/env bash
# android/build.sh: PLIME's Android app, fcitx5-android with its Rime addon built in, rime-ice with PinyinLM and one
# model, as one APK per model.
#
# usage: android/build.sh <OUT_DIR> [standard|large]...   (both when none is named)
#
# Writes <OUT_DIR>/plime-<VERSION>-android-arm64-<model>.apk. Runs on Linux x86_64, from the pixi environment of
# android/pixi.toml (OpenJDK, extra-cmake-modules, gettext); the Android SDK must hold what fcitx5-android 0.1.3
# builds with (NDK 28.0.13004108, CMake 3.31.6, platform 36, build-tools 36.1.0).
#
# Steps, each one skipped when its result is already there:
#   1. fcitx5-android at the tag 0.1.3 with its submodules, into build/android/fcitx5-android; then reset to the tag
#      and given android/patches/*.patch and the files of android/overlay/.
#   2. Large only: librime with librime-lua against LuaJIT (android/build-rime-luajit.sh), into
#      build/android/rime-luajit/.
#   3. The Rime data (data/build.sh build/data) and, for each model, a directory build/android/rime-data-<model>/
#      holding it with the model as pinyinlm.safetensors.
#   4. Gradle's release build of :app, signed with the key in pass (SIGNING_KEY/plime/android-keystore and
#      SIGNING_KEY/plime/android-password). The Rime addon's CMake installs build/android/rime-data-<model>/ into the
#      app's assets as Rime's shared data (usr/share/rime-data), which is emptied before each build so that nothing
#      of the other model's or an older data set stays.
#
# Environment:
#   VERSION        the app's version (default 0.1.0)
#   ANDROID_HOME   the Android SDK (default ~/Android/Sdk)
#   JOBS           build jobs (default 16)
#   RIME_ICE_GIT, RIME_LM, MODEL_STANDARD, MODEL_LARGE   passed on to data/build.sh
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
root=$(dirname "$here")
[ $# -ge 1 ] || { echo "usage: $0 <OUT_DIR> [standard|large]..." >&2; exit 2; }
mkdir -p "$1"; out=$(cd "$1" && pwd); shift
models=("$@"); [ ${#models[@]} -gt 0 ] || models=(standard large)
for m in "${models[@]}"; do case $m in standard|large) ;; *) echo "unknown model: $m" >&2; exit 2;; esac; done

VERSION=${VERSION:-0.1.0}
export ANDROID_HOME=${ANDROID_HOME:-$HOME/Android/Sdk}
JOBS=${JOBS:-16}
upstream_tag=0.1.3
work=$root/build/android
src=$work/fcitx5-android
pixi_run=(pixi run --manifest-path "$here/pixi.toml")

# 1. the source
if [ ! -d "$src/.git" ]; then
  git clone -q --branch "$upstream_tag" https://github.com/fcitx5-android/fcitx5-android.git "$src"
fi
git -C "$src" checkout -q -f "$upstream_tag"
git -C "$src" submodule update -q --init --recursive --depth 1 --jobs 8
git -C "$src" submodule foreach -q --recursive 'git checkout -q -f'
for p in "$here"/patches/*.patch; do git -C "$src" apply "$p"; done
cp -r "$here/overlay/." "$src/"
echo "sdk.dir=$ANDROID_HOME" > "$src/local.properties"

# 2. librime against LuaJIT
if [[ " ${models[*]} " == *" large "* ]] && [ ! -e "$work/rime-luajit/lib/librime.a" ]; then
  JOBS=$JOBS "$here/build-rime-luajit.sh" "$work/rime-luajit-src" "$src/lib/fcitx5/src/main/cpp/prebuilt" \
    "$work/rime-luajit"
fi

# 3. the data
[ -e "$root/build/data/SHA256SUMS" ] || "$root/data/build.sh" "$root/build/data"
for m in "${models[@]}"; do
  d=$work/rime-data-$m
  rm -rf "$d" "$work/assets-$m"
  cp -r "$root/build/data/rime" "$d"
  cp "$root/build/data/models/$m/pinyinlm.safetensors" "$d/"
done

# 4. the APKs, signed with PLIME's key
SIGN_KEY_BASE64=$(pass show SIGNING_KEY/plime/android-keystore | head -1)
SIGN_KEY_PWD=$(pass show SIGNING_KEY/plime/android-password | head -1)
export SIGN_KEY_BASE64 SIGN_KEY_PWD SIGN_KEY_ALIAS=plime
for m in "${models[@]}"; do
  rm -rf "$src/app/src/main/assets/usr/share/rime-data"
  args=(-PbuildABI=arm64-v8a -PbuildVersionName="$VERSION" -PplimeModel="$m" -PplimeRimeData="$work/rime-data-$m")
  [ "$m" = large ] && args+=(-PplimeRimePrefix="$work/rime-luajit")
  (cd "$src" && "${pixi_run[@]}" ./gradlew --no-configuration-cache --max-workers="$JOBS" "${args[@]}" \
    :app:assembleRelease)
  apk=$(ls "$src"/app/build/outputs/apk/release/*-arm64-v8a-release.apk)
  cp "$apk" "$out/plime-$VERSION-android-arm64-$m.apk"
  echo "wrote $out/plime-$VERSION-android-arm64-$m.apk"
done

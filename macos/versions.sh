# shellcheck shell=bash
# macos/versions.sh: what the macOS package is built from, sourced by the build scripts.
# Every download is checked against the SHA-256 given here; a rolling release that changed fails the build.

PLIME_VERSION=${PLIME_VERSION:-0.1.0} # the package's version; the release workflow sets it

# Fcitx5 for macOS, the newest release (fcitx-contrib/fcitx5-macos), and its Rime plugin of the same release
# (fcitx-contrib/fcitx5-plugins, tag macos-<version>).
FCITX5_MACOS=0.4.2
FCITX5_URL=https://github.com/fcitx-contrib/fcitx5-macos/releases/download/$FCITX5_MACOS
PLUGINS_TAG=macos-$FCITX5_MACOS
PLUGINS_COMMIT=1e621f50ce89d1fea33a9da580767d085bc5e8ff # fcitx5-plugins at tag macos-0.4.2
PLUGINS_URL=https://github.com/fcitx-contrib/fcitx5-plugins/releases/download/$PLUGINS_TAG

# fcitx5-prebuilder at the last commit before Fcitx5 for macOS 0.4.2 (2026-11-05): librime 7bc3fb0 (1.17.0 and 66
# commits), librime-lua 6da5d6c, the static libraries the stock plugin links. Its rolling `macos` release holds the
# libraries librime needs; none of them changed between that commit and the release's build of 2026-11-17.
PREBUILDER_COMMIT=b52986a644f583ea44dca9daa7362c82e9069fde
PREBUILDER_URL=https://github.com/fcitx-contrib/fcitx5-prebuilder/releases/download/macos

# LuaJIT, the head of its v2.1 branch (LuaJIT releases from that branch only).
LUAJIT_COMMIT=b82d612fe6d4d9901e63cb9fb9d7ddd201b03180 # 2026-11-28

sha256_of() {
  case $1 in
    Fcitx5-arm64.tar.bz2) echo df2145758531964d8255ea43b340938ea35554719217ff30655726311aea7482 ;;
    Fcitx5-x86_64.tar.bz2) echo 38ad2f31d23ac5fea30c81fa37ffb9b7a4ab0b911aa44c00af9cb63e28b1ce82 ;;
    Fcitx5-arm64-dev.tar.bz2) echo 4196195e5d92cd127e5cc2a566df6856eae7a32b73d7512583ff2b7107b05025 ;;
    Fcitx5-x86_64-dev.tar.bz2) echo 660390e62706605b5e4adbd8884084383ecd800028b1b4ea28c4e8977ffa3538 ;;
    rime-arm64.tar.bz2) echo 446ec169aaeb924c60adb9b75d3bce70660203173c48d7d92b03582940449bb2 ;;
    rime-x86_64.tar.bz2) echo 53e473bb43436286046e33db1f3c3d6f0925da83a3dacd1480660f50998c195b ;;
    rime-any.tar.bz2) echo e6782317634d62a91cbedac9d6ab16f1ccd5968254ef0ae27eebcfc07be0563e ;;
    boost-arm64.tar.bz2) echo 7bfe7fa33a0231a7fbd9579448e2c8002edf3878654c57c46edf393820eafb9e ;;
    boost-x86_64.tar.bz2) echo 5cc1f7c72e46b556a07eeb980d4cc8ee2f4225b0db945ef26ee603dc240e113a ;;
    glog-arm64.tar.bz2) echo 4309b735faed3931d5cf95dcad7b65b61f90174dc58d9c420cda090840b01ff5 ;;
    glog-x86_64.tar.bz2) echo c4be1f7e1a7c991606af678e864204efa6dca408411ee3847cd8d9528b62d3f9 ;;
    leveldb-arm64.tar.bz2) echo d8db7166b0a5f89a5f9107f1b7bb9119fe68c4a6bb7ac62ad5e8c863f704d9f0 ;;
    leveldb-x86_64.tar.bz2) echo 2ddc3bd88dde93c24c2b05d8761f97cb5e942c8f22dd241fdc5b367e6d44e3f0 ;;
    marisa-arm64.tar.bz2) echo eecef6d55e9350bd0608a1346cd78f1c96050e33328258c32724856dcc7f7b18 ;;
    marisa-x86_64.tar.bz2) echo 18dd68e8113b54734f18c9653619bcb2aedca21ae542a6bb9b8702ae5a670472 ;;
    opencc-arm64.tar.bz2) echo 1db818b243f55ebc1a8011eb0731f26750a5eb698e9e38e157b1cc2baba2bf18 ;;
    opencc-x86_64.tar.bz2) echo 4269a2af442428b903053068ab210e687f1ca9a459543ae7932b1b2bedfb328c ;;
    yaml-cpp-arm64.tar.bz2) echo f54e147581fced2c990f0ba3933b293998b0b54ba3ba74c341d2ebce18b17c7e ;;
    yaml-cpp-x86_64.tar.bz2) echo f3471fc25449170ac478f119d02a1b525c754d4892fff2ffc2e03e2d19aadf54 ;;
    *) echo "no checksum for $1" >&2; return 1 ;;
  esac
}

# fetch <URL> <CACHE_DIR>: download once into CACHE_DIR, check its SHA-256, print its path.
fetch() {
  local url=$1 cache=$2 name want got
  name=${url##*/}
  want=$(sha256_of "$name")
  mkdir -p "$cache"
  if [ ! -f "$cache/$name" ]; then
    curl --retry 3 -fsSL -o "$cache/$name.part" "$url"
    mv "$cache/$name.part" "$cache/$name"
  fi
  got=$(shasum -a 256 "$cache/$name" | cut -d' ' -f1)
  if [ "$got" != "$want" ]; then
    echo "checksum mismatch for $name: $got, expected $want" >&2
    return 1
  fi
  echo "$cache/$name"
}

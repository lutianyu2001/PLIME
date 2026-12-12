# shellcheck shell=bash
# macos/sign.sh: code signing for the package, sourced by build.sh.
#
# SIGN_APP and SIGN_PKG name the Developer ID Application and Developer ID Installer identities in the keychain, and
# NOTARY_PROFILE the credentials stored with `xcrun notarytool store-credentials`. Without SIGN_APP everything is
# signed ad hoc, without SIGN_PKG the package is unsigned, without NOTARY_PROFILE it is not notarized.
#
# Fcitx5 needs three exceptions from the hardened runtime (fcitx5.entitlements): allow-jit for the Large model's
# LuaJIT on Apple silicon and JavaScriptCore, allow-unsigned-executable-memory for LuaJIT on Intel, and
# disable-library-validation for plugins that Fcitx5's own plugin manager installs, which are signed ad hoc.
SIGN_APP=${SIGN_APP:-}
SIGN_PKG=${SIGN_PKG:-}
NOTARY_PROFILE=${NOTARY_PROFILE:-}

sign() { # sign <codesign options and files>...
  if [ -n "$SIGN_APP" ]; then
    codesign --force --options runtime --timestamp --sign "$SIGN_APP" "$@"
  else
    codesign --force --sign - "$@"
  fi
}

# sign_machos <DIR>: every Mach-O file under DIR, libraries before the programs that load them
sign_machos() {
  local f kind
  for kind in 'bundle|dynamically linked' 'executable'; do
    while IFS= read -r -d '' f; do
      file -b "$f" | head -1 | grep -Eq "^Mach-O.*($kind)" && sign "$f"
    done < <(find "$1" -type f -print0)
  done
  return 0
}

pack() { # pack <DIR> <TARBALL>: DIR's contents, without macOS's extra attribute files
  (cd "$1" && COPYFILE_DISABLE=1 tar cjf "$2" -- *)
}

# signed_app <TARBALL> <OUT_PREFIX> <ENTITLEMENTS> <TMP>: Fcitx5.app signed, once with each menu bar icon, as
# OUT_PREFIX-menu15.tar.bz2 and OUT_PREFIX-menu26.tar.bz2 (the icon is under the app's seal, so setup.sh cannot
# put it in afterwards).
signed_app() {
  local icon app
  for icon in 15 26; do
    rm -rf "$4"; mkdir -p "$4"
    tar xjf "$1" -C "$4"
    app=$4/Fcitx5.app
    cp "$app/Contents/Resources/menu_icon_$icon.pdf" "$app/Contents/Resources/menu_icon.pdf"
    xattr -cr "$app"
    sign_machos "$app"
    sign --entitlements "$3" "$app"
    codesign --verify --deep --strict "$app"
    pack "$4" "$2-menu$icon.tar.bz2"
  done
  rm -rf "$4"
}

signed_plugin() { # signed_plugin <TARBALL> <OUT_TARBALL> <TMP>
  rm -rf "$3"; mkdir -p "$3"
  tar xjf "$1" -C "$3"
  sign_machos "$3"
  pack "$3" "$2"
  rm -rf "$3"
}

notarize() { # notarize <PKG>: submit, wait, staple; prints Apple's log when it is refused
  local r id
  r=$(xcrun notarytool submit "$1" --keychain-profile "$NOTARY_PROFILE" --wait --output-format plist) || true
  id=$(plutil -extract id raw - <<< "$r") || { printf '%s\n' "$r" >&2; return 1; }
  if [ "$(plutil -extract status raw - <<< "$r")" != Accepted ]; then
    xcrun notarytool log "$id" --keychain-profile "$NOTARY_PROFILE" >&2
    return 1
  fi
  echo "notarized: $id"
  xcrun stapler staple "$1"
}

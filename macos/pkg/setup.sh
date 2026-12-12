#!/bin/bash
# setup.sh <standard|large>: sets PLIME up for the user logged in at the Mac. The package's postinstall runs it as
# root from /Library/Application Support/PLIME, where the package put everything it needs. It does what Fcitx5 for
# macOS's own installer does (fcitx5-macos-installer's install.sh), then adds PLIME's part:
#   1. Fcitx5.app into /Library/Input Methods (this Mac's architecture and macOS's menu bar icon), signed when the
#      package was built, so nothing in it may change here; a running Fcitx5 is stopped first, so that it neither
#      runs from a replaced app nor writes Rime's user.yaml over step 3's change when it exits.
#   2. The Rime plugin into ~/Library/fcitx5: the stock one for the Standard model, the LuaJIT one for the Large.
#   3. The Rime user directory ~/.local/share/fcitx5/rime: rime-ice with PinyinLM, and the chosen model as
#      pinyinlm.safetensors. A directory PLIME did not make is moved aside to rime.backup-<time> first; one it made
#      keeps the user's own files (user dictionaries, sync, a rime_ice.custom.yaml of their own) and gets the
#      shipped files again. A rime_ice.custom.yaml holding PinyinLM's translator is an older PLIME's patch, now in
#      plime.yaml, and is removed so that the patch does not apply twice. Emoji candidates start off, while
#      rime-ice started them on and Rime saves the switch's state in user.yaml: the first install of this kind
#      removes the saved state once (var/option/emoji) and notes it in .plime, so that a later install keeps a
#      choice the user made since.
#   4. ~/.config/fcitx5: Rime as the input method (an existing profile without Rime is moved aside), active by
#      default; the Windows 11 theme in the candidate panel's settings (conf/webpanel.conf), keeping its other
#      settings, and in the theme list (~/.local/share/fcitx5/theme/win11.conf).
#   5. Fcitx5 registered and enabled as an input source, and started.
# Rime deploys rime-ice by itself when Fcitx5 next starts.
set -euo pipefail
model=${1:-}
case $model in standard|large) ;; *) echo "usage: $0 <standard|large>" >&2; exit 2 ;; esac
share="/Library/Application Support/PLIME"
app="/Library/Input Methods/Fcitx5.app"
arch=$(uname -m)
user=$(stat -f%Su /dev/console)
if [ -z "$user" ] || [ "$user" = root ] || [ "$user" = loginwindow ]; then
  echo "PLIME: nobody is logged in at this Mac" >&2
  exit 1
fi
home=$(dscl . -read "/Users/$user" NFSHomeDirectory | awk '{print $2}')
uid=$(id -u "$user")
gid=$(id -g "$user")
stamp=$(date +%Y%m%d-%H%M%S)
echo "PLIME: setting up the $model model for $user ($home) on $arch"

as_user() { launchctl asuser "$uid" sudo -u "$user" "$@"; }
own() { chown -R "$uid:$gid" "$@"; }
mkdir_user() { # mkdir_user <DIR>...: create as the user, so that parents made on the way are the user's too
  for d in "$@"; do as_user mkdir -p "$d"; done
}

# 1. Fcitx5
if pgrep -x Fcitx5 > /dev/null; then
  killall Fcitx5 || true
  for _ in 1 2 3 4 5 6 7 8 9 10; do pgrep -x Fcitx5 > /dev/null || break; sleep 0.5; done
fi
rm -rf "$app"
mkdir -p "/Library/Input Methods"
icon=15 # the menu bar icon's design changed with macOS 26; the app comes signed with each
[ "$(sw_vers -productVersion | cut -d. -f1)" -lt 26 ] || icon=26
tar xjf "$share/fcitx5/Fcitx5-$arch-menu$icon.tar.bz2" -C "/Library/Input Methods"
/usr/bin/xattr -dr com.apple.quarantine "$app"

# 2. The Rime plugin
data="$home/Library/fcitx5"
mkdir_user "$data"
engine="rime-$arch"
[ "$model" = large ] && engine="rime-jit-$arch"
tar xjf "$share/plugins/rime-any.tar.bz2" -C "$data"
tar xjf "$share/plugins/$engine.tar.bz2" -C "$data"
own "$data"

# 3. The Rime user directory
local_dir="$home/.local/share/fcitx5"
rime="$local_dir/rime"
mkdir_user "$local_dir"
if [ -d "$rime" ] && [ ! -f "$rime/.plime" ]; then
  mv "$rime" "$rime.backup-$stamp"
  echo "PLIME: moved the existing Rime directory to $rime.backup-$stamp"
fi
mkdir -p "$rime"
if grep -qs 'sentence_maker' "$rime/rime_ice.custom.yaml"; then
  rm "$rime/rime_ice.custom.yaml"
fi
cp -R "$share/rime/." "$rime/"
cp "$share/models/$model/pinyinlm.safetensors" "$rime/pinyinlm.safetensors"
if [ -f "$rime/user.yaml" ] && ! grep -qs '^emoji_cleared=' "$rime/.plime"; then
  awk '/^  option:$/ { opt = 1; print; next }
       opt && /^    / { if ($0 !~ /^    emoji:/) print; next }
       { opt = 0; print }' "$rime/user.yaml" > "$rime/user.yaml.plime"
  cat "$rime/user.yaml.plime" > "$rime/user.yaml"
  rm "$rime/user.yaml.plime"
fi
printf 'model=%s\ninstalled=%s\nemoji_cleared=%s\n' "$model" "$stamp" "$stamp" > "$rime/.plime"
mkdir -p "$local_dir/theme"
cp "$share/theme/win11.conf" "$local_dir/theme/win11.conf"
own "$local_dir"

# 4. Fcitx5's configuration
config="$home/.config/fcitx5"
mkdir_user "$config/conf"
if [ -f "$config/profile" ] && ! grep -q '^Name=rime$' "$config/profile"; then
  mv "$config/profile" "$config/profile.backup-$stamp"
fi
[ -f "$config/profile" ] || cp "$share/config/profile" "$config/profile"
[ -f "$config/config" ] || cp "$share/config/config" "$config/config"
panel="$config/conf/webpanel.conf"
if [ -f "$panel" ]; then
  # keep the sections that are not the theme's (those an exported theme leaves out), then the theme
  awk '/^\[/ { keep = ($0 == "[Basic]" || $0 == "[ScrollMode]" || $0 == "[Advanced]" || $0 ~ /^\[(Basic|ScrollMode|Advanced)\//) }
       keep' "$panel" > "$panel.plime"
  cat "$share/theme/win11.conf" >> "$panel.plime"
  mv "$panel.plime" "$panel"
else
  cp "$share/theme/win11.conf" "$panel"
fi
own "$config"

# 5. The input source
"$share/bin/register_im"
as_user "$share/bin/PLIME" # enable_im.swift; macOS asks the user to allow it
# Fcitx5 for macOS's installer app leaves the restart to its Start typing button, which selects the input source;
# a package has no such step, so Fcitx5 is started here, as the user, which also deploys Rime before the first use.
as_user open -g "$app"
echo "PLIME: done"

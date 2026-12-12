#!/bin/bash
# Puts PLIME into one user's home: rime-ice with PinyinLM and a model into <DATA_HOME>/fcitx5/rime, the Windows 11
# themes into <DATA_HOME>/fcitx5/themes, and in <CONFIG_HOME>/fcitx5 the classic UI set to them and Rime added to
# the input methods. install.sh runs it for the user who installs, and as root for /etc/skel and for the other
# users who have PLIME.
#
# usage: home.sh <DATA_HOME> <CONFIG_HOME> <standard|large> [<OWNER>]
#        home.sh --models          (as root) the model of each other user who has PLIME, one a line
#        home.sh --others <MODEL>  (as root) /etc/skel with <MODEL>, and every other user who has PLIME with theirs
#   <OWNER>  the user the files go to, when run as root for someone else
# Env: PLIME_ZH=1 for messages in Chinese; PLIME_SELF, the user who installs, whom --models and --others skip.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
say() { if [ "${PLIME_ZH:-0}" = 1 ]; then printf '%s\n' "$1"; else printf '%s\n' "$2"; fi; }

# the users with a home of their own and PLIME in it: NAME<TAB>HOME
plime_users() {
  getent passwd | awk -F: -v self="${PLIME_SELF:-}" '$3 >= 1000 && $3 < 60000 && $1 != self {print $1 "\t" $6}' |
    while IFS=$'\t' read -r name home; do
      if [ -f "$home/.local/share/fcitx5/rime/.plime" ]; then printf '%s\t%s\n' "$name" "$home"; fi
    done
}
model_of() { sed -n 's/^model=//p' "$1/.local/share/fcitx5/rime/.plime" | head -n 1; }

case ${1:-} in
  --models)
    plime_users | while IFS=$'\t' read -r _ home; do model_of "$home"; done
    exit 0 ;;
  --others)
    bash "$here/home.sh" /etc/skel/.local/share /etc/skel/.config "$2"
    plime_users | while IFS=$'\t' read -r name home; do
      m=$(model_of "$home"); case $m in standard|large) ;; *) m=$2 ;; esac
      bash "$here/home.sh" "$home/.local/share" "$home/.config" "$m" "$name"
      say "已更新用户 $name（模型：$m）" "Updated user $name (model: $m)"
    done
    exit 0 ;;
esac

data=$1 conf=$2/fcitx5 model=$3 owner=${4:-}
# a directory made for someone else is theirs, its parents included
mk() {
  local d
  for d in "$@"; do
    [ -d "$d" ] && continue
    mk "$(dirname "$d")"
    mkdir "$d"
    if [ -n "$owner" ]; then chown "$owner:" "$d"; fi
  done
}

# --- the Rime data and the model ---------------------------------------------------------------------------
rime=$data/fcitx5/rime
if [ -d "$rime" ] && [ ! -f "$rime/.plime" ]; then
  bak=$rime.backup-$(date +%Y%m%d-%H%M%S)
  mv "$rime" "$bak"
  say "原来的 Rime 目录已移到 $bak" "The Rime directory there was moved to $bak"
fi
mk "$rime"
# PLIME's patch is plime.yaml; a rime_ice.custom.yaml that loads the sentence maker is an older PLIME's and would
# apply it a second time
if grep -qs 'sentence_maker' "$rime/rime_ice.custom.yaml"; then rm -f "$rime/rime_ice.custom.yaml"; fi
# the user's own files (user dictionaries, sync, custom files of their own) stay; PLIME's files are replaced
cp -r "$here/rime/." "$rime/"
cp "$here/models/$model/pinyinlm.safetensors" "$rime/pinyinlm.safetensors.tmp"
mv -f "$rime/pinyinlm.safetensors.tmp" "$rime/pinyinlm.safetensors"
# rime-ice starts with emoji candidates on and Rime saves that in user.yaml; PLIME starts with them off, so the
# saved state is cleared once for each Rime directory, and a choice the user makes afterwards stays
cleared=$(grep -sx 'emoji_cleared=1' "$rime/.plime" || true)
if [ -z "$cleared" ] && [ -f "$rime/user.yaml" ]; then
  awk '
    /^[^ ]/ { var = ($0 ~ /^var:/); opt = 0 }
    var && /^  [^ ]/ { opt = ($0 ~ /^  option:/) }
    var && opt && /^    emoji:/ { next }
    { print }
  ' "$rime/user.yaml" > "$rime/user.yaml.tmp" && mv "$rime/user.yaml.tmp" "$rime/user.yaml"
fi
printf 'model=%s\nemoji_cleared=1\n' "$model" > "$rime/.plime"

# --- the theme ---------------------------------------------------------------------------------------------
mk "$data/fcitx5/themes" "$conf/conf"
cp -r "$here/themes/." "$data/fcitx5/themes/"
setkey() { # setkey FILE KEY VALUE: sets KEY in the file's top section
  local f=$1 k=$2 v=$3
  touch "$f"
  if grep -q "^$k=" "$f"; then sed -i "s|^$k=.*|$k=$v|" "$f"
  else
    awk -v l="$k=$v" 'BEGIN{d=0} /^\[/ && !d {print l; d=1} {print} END{if(!d) print l}' "$f" > "$f.tmp"
    mv "$f.tmp" "$f"
  fi
}
setkey "$conf/conf/classicui.conf" Theme win11-light
setkey "$conf/conf/classicui.conf" DarkTheme win11-dark
setkey "$conf/conf/classicui.conf" UseDarkTheme True

# --- Rime among fcitx5's input methods ---------------------------------------------------------------------
profile=$conf/profile
if [ ! -f "$profile" ]; then
  layout=us
  cat > "$profile" <<EOF
[Groups/0]
Name=Default
Default Layout=$layout
DefaultIM=rime

[Groups/0/Items/0]
Name=keyboard-$layout
Layout=

[Groups/0/Items/1]
Name=rime
Layout=

[GroupOrder]
0=Default
EOF
elif ! grep -qx 'Name=rime' "$profile"; then
  # added as the last item of the first group, which then starts with it
  awk '
    /^\[Groups\/0\/Items\/[0-9]+\]$/ { n = substr($0, 16) + 1 }
    /^DefaultIM=/ && !d { print "DefaultIM=rime"; d = 1; next }
    { print }
    END { printf "\n[Groups/0/Items/%d]\nName=rime\nLayout=\n", n }
  ' "$profile" > "$profile.tmp" && mv "$profile.tmp" "$profile"
fi

if [ -n "$owner" ]; then chown -R "$owner:" "$data/fcitx5" "$conf"; fi

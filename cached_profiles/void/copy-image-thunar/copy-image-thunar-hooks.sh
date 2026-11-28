# shellcheck shell=bash
# ==============================================================================
# PNIX PROFILE HOOKS (copy-image-thunar)
# ==============================================================================
# Sourced by the backend drivers after <name>.conf, only when the hook exists.
# Nạp bởi driver backend ngay sau <name>.conf, chỉ khi hook được định nghĩa.
#
# [settings]
# Hooks run as the invoking user after the backend finished. They see NAME,
# PKG_NAME and PKG_VERSION. A non-zero exit aborts the run.
# Hook chạy bằng user đang gọi lệnh, sau khi backend xong.
#
# [hooks]
# post_install/post_upgrade install the helper and the Thunar custom action.
# post_remove removes the action block and the helper.
# ==============================================================================

copy_image_script() {
  printf '%s\n' "${HOME}/.local/bin/pnix-copy-image-thunar"
}

copy_image_uca() {
  printf '%s\n' "${HOME}/.config/Thunar/uca.xml"
}

xml_escape() {
  sed -e 's/&/\&amp;/g' -e 's/</\&lt;/g' -e 's/>/\&gt;/g' -e 's/"/\&quot;/g'
}

thunar_has_action() {
  local uca="$1"
  grep -q '<unique-id>pnix-copy-image</unique-id>' "$uca"
}

thunar_add_action() {
  local helper="$1" uca escaped
  uca="$(copy_image_uca)"
  mkdir -p "$(dirname "$uca")" || return 1
  if [ ! -f "$uca" ]; then
    printf '<?xml version="1.0" encoding="UTF-8"?>\n<actions>\n</actions>\n' > "$uca" || return 1
  fi
  if thunar_has_action "$uca"; then
    return 0
  fi
  cp "$uca" "${uca}.pnix-bak" || return 1
  escaped="$(printf '%s' "$helper" | xml_escape)"
  sed -i '/<\/actions>/d' "$uca" || return 1
  cat >> "$uca" <<EOF
<action>
  <icon>image-x-generic</icon>
  <name>Copy image to clipboard</name>
  <unique-id>pnix-copy-image</unique-id>
  <command>"$escaped" %f</command>
  <description>Copy image pixels for pasting into office documents</description>
  <range>*</range>
  <patterns>*</patterns>
  <image-files/>
</action>
</actions>
EOF
}

thunar_remove_action() {
  local uca tmp
  uca="$(copy_image_uca)"
  [ -f "$uca" ] || return 0
  thunar_has_action "$uca" || return 0
  cp "$uca" "${uca}.pnix-bak" || true
  tmp="${uca}.pnix.$$"
  awk '
    /<action>/ { buf = $0 "\n"; in_action = 1; next }
    in_action {
      buf = buf $0 "\n"
      if ($0 ~ /<\/action>/) {
        if (buf !~ /pnix-copy-image/) printf "%s", buf
        in_action = 0
      }
      next
    }
    { print }
  ' "$uca" > "$tmp" || {
    rm -f "$tmp"
    return 1
  }
  mv "$tmp" "$uca" || {
    rm -f "$tmp"
    return 1
  }
}

copy_image_deploy() {
  local src helper
  src="${PNIX_PROFILE_DIR:-}/assets/pnix-copy-image-thunar"
  helper="$(copy_image_script)"
  if [ ! -f "$src" ]; then
    pnix_hook_error "$(pnix_hook_msg hook.asset.missing \
      'Missing profile asset: %s' "$src")"
    return 1
  fi
  install -Dm755 "$src" "$helper" || return 1
  if ! thunar_add_action "$helper"; then
    pnix_hook_error "$(pnix_hook_msg hook.action.failed \
      'Could not update the Thunar action')"
    return 1
  fi
  pnix_hook_ok "$(pnix_hook_msg hook.install.done \
    'Installed the Thunar image clipboard action')"
}

post_install() {
  copy_image_deploy
}

post_upgrade() {
  copy_image_deploy
}

post_remove() {
  local helper
  helper="$(copy_image_script)"
  thunar_remove_action || true
  if [ "${PNIX_OWNED_CLEANUP:-0}" != "1" ]; then
    rm -f "$helper"
  fi
  pnix_hook_ok "$(pnix_hook_msg hook.remove.done \
    'Removed the Thunar image clipboard action')"
}

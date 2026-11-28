# shellcheck shell=bash
# ==============================================================================
# PNIX PROFILE HOOKS (copy-image-to-clipboard)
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
# post_install/post_upgrade install the shared helper and write the action of
# every file manager found in PATH. post_remove removes all three actions and
# the helper.
# ==============================================================================

# Print the installed helper path.
copy_image_script() {
  printf '%s\n' "${HOME}/.local/bin/pnix-copy-image"
}

# Print the Thunar custom-action file (shared with the user's own actions).
copy_image_thunar_uca() {
  printf '%s\n' "${HOME}/.config/Thunar/uca.xml"
}

# Print the Nemo action file path.
copy_image_nemo_action() {
  printf '%s\n' "${HOME}/.local/share/nemo/actions/pnix-copy-image.nemo_action"
}

# Print the Dolphin service-menu file path.
copy_image_dolphin_service() {
  printf '%s\n' "${HOME}/.local/share/kio/servicemenus/pnix-copy-image.desktop"
}

# Print the file managers to configure: explicit override or detected in PATH.
copy_image_managers() {
  local manager
  case "${PNIX_COPY_IMAGE_MANAGERS:-}" in
    '') ;;
    none) return 0 ;;
    *)
      printf '%s\n' ${PNIX_COPY_IMAGE_MANAGERS}
      return 0
      ;;
  esac
  for manager in thunar nemo dolphin; do
    command -v "$manager" > /dev/null 2>&1 && printf '%s\n' "$manager"
  done
}

# Escape XML metacharacters for Thunar's uca.xml.
xml_escape() {
  sed -e 's/&/\&amp;/g' -e 's/</\&lt;/g' -e 's/>/\&gt;/g' -e 's/"/\&quot;/g'
}

# Report whether uca.xml already contains the pnix action.
thunar_has_action() {
  local uca="$1"
  grep -q '<unique-id>pnix-copy-image</unique-id>' "$uca"
}

# Print the uca.xml block that carries the pnix action.
thunar_action_block() {
  local uca="$1"
  awk '
    /<action>/ { buf = $0 "\n"; in_action = 1; next }
    in_action {
      buf = buf $0 "\n"
      if ($0 ~ /<\/action>/) {
        if (buf ~ /<unique-id>pnix-copy-image<\/unique-id>/) printf "%s", buf
        in_action = 0
      }
      next
    }
  ' "$uca"
}

# Delete the pnix action block from uca.xml, keeping other actions.
thunar_strip_action() {
  local uca="$1" tmp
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

# Write the pnix action, replacing a stale block that points elsewhere.
thunar_add_action() {
  local helper="$1" uca escaped expected
  uca="$(copy_image_thunar_uca)"
  mkdir -p "$(dirname "$uca")" || return 1
  if [ ! -f "$uca" ]; then
    printf '<?xml version="1.0" encoding="UTF-8"?>\n<actions>\n</actions>\n' > "$uca" || return 1
  fi
  escaped="$(printf '%s' "$helper" | xml_escape)"
  expected="<command>\"$escaped\" %f</command>"
  if thunar_has_action "$uca" && thunar_action_block "$uca" | grep -qF -- "$expected"; then
    return 0
  fi
  cp "$uca" "${uca}.pnix-bak" || return 1
  if thunar_has_action "$uca"; then
    thunar_strip_action "$uca" || return 1
  fi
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

# Remove only the pnix action from uca.xml.
thunar_remove_action() {
  local uca
  uca="$(copy_image_thunar_uca)"
  [ -f "$uca" ] || return 0
  thunar_has_action "$uca" || return 0
  cp "$uca" "${uca}.pnix-bak" || true
  thunar_strip_action "$uca"
}

# Write the Nemo action file.
nemo_add_action() {
  local helper action
  helper="$(copy_image_script)"
  action="$(copy_image_nemo_action)"
  mkdir -p "$(dirname "$action")" || return 1
  cat > "$action" <<EOF
[Nemo Action]
Name=Copy image to clipboard
Comment=Copy image pixels for pasting into office documents
Exec="$helper" %f
Icon-Name=image-x-generic
Selection=s
Extensions=any;
MimeType=image/*;
EOF
  chmod 644 "$action" || return 1
}

# Remove the Nemo action file.
nemo_remove_action() {
  rm -f "$(copy_image_nemo_action)"
}

# Write the Dolphin service-menu file.
dolphin_add_action() {
  local helper action
  helper="$(copy_image_script)"
  action="$(copy_image_dolphin_service)"
  mkdir -p "$(dirname "$action")" || return 1
  cat > "$action" <<EOF
[Desktop Entry]
Type=Service
X-KDE-ServiceTypes=KonqPopupMenu/Plugin
MimeType=image/*;
Actions=copyImage;
X-KDE-Priority=TopLevel

[Desktop Action copyImage]
Name=Copy image to clipboard
Icon=image-x-generic
Exec="$helper" %f
EOF
  chmod 644 "$action" || return 1
}

# Remove the Dolphin service-menu file.
dolphin_remove_action() {
  rm -f "$(copy_image_dolphin_service)"
}

# Install the helper and the action of every detected file manager.
copy_image_deploy() {
  local src helper managers manager failed
  src="${PNIX_PROFILE_DIR:-}/assets/pnix-copy-image"
  helper="$(copy_image_script)"
  if [ ! -f "$src" ]; then
    pnix_hook_error "$(pnix_hook_msg hook.asset.missing \
      'Missing profile asset: %s' "$src")"
    return 1
  fi
  install -Dm755 "$src" "$helper" || return 1

  managers="$(copy_image_managers)"
  if [ -z "$managers" ]; then
    pnix_hook_warn "$(pnix_hook_msg hook.manager.none \
      'No supported file manager found (thunar, nemo, dolphin)')"
    return 0
  fi

  for manager in $managers; do
    case "$manager" in
      thunar) thunar_add_action "$helper" ;;
      nemo) nemo_add_action ;;
      dolphin) dolphin_add_action ;;
      *) continue ;;
    esac || {
      failed="$manager"
      break
    }
  done
  if [ -n "${failed:-}" ]; then
    pnix_hook_error "$(pnix_hook_msg hook.action.failed \
      'Could not write the %s action' "$failed")"
    return 1
  fi
  pnix_hook_ok "$(pnix_hook_msg hook.install.done \
    'Installed the image clipboard action for: %s' \
    "$(printf '%s' "$managers" | tr '\n' ' ')")"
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
  nemo_remove_action || true
  dolphin_remove_action || true
  if [ "${PNIX_OWNED_CLEANUP:-0}" != "1" ]; then
    rm -f "$helper"
  fi
  pnix_hook_ok "$(pnix_hook_msg hook.remove.done \
    'Removed the image clipboard action')"
}

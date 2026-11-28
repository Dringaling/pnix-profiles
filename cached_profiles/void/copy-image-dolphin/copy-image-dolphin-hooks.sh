# shellcheck shell=bash
# ==============================================================================
# PNIX PROFILE HOOKS (copy-image-dolphin)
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
# post_install/post_upgrade install the helper and the Dolphin service menu.
# post_remove removes the service menu and the helper.
# ==============================================================================

copy_image_script() {
  printf '%s\n' "${HOME}/.local/bin/pnix-copy-image-dolphin"
}

copy_image_action() {
  printf '%s\n' "${HOME}/.local/share/kio/servicemenus/pnix-copy-image.desktop"
}

copy_image_deploy() {
  local src helper action
  src="${PNIX_PROFILE_DIR:-}/assets/pnix-copy-image-dolphin"
  helper="$(copy_image_script)"
  action="$(copy_image_action)"
  if [ ! -f "$src" ]; then
    pnix_hook_error "$(pnix_hook_msg hook.asset.missing \
      'Missing profile asset: %s' "$src")"
    return 1
  fi
  install -Dm755 "$src" "$helper" || return 1
  mkdir -p "$(dirname "$action")" || return 1
  cat > "$action" <<EOF
[Desktop Entry]
Type=Service
ServiceTypes=KonqPopupMenu/Plugin
X-KDE-ServiceTypes=KonqPopupMenu/Plugin
MimeType=image/*;
Actions=copyImage;
X-KDE-Priority=TopLevel
X-KDE-MultipleFiles=false

[Desktop Action copyImage]
Name=Copy image to clipboard
Icon=image-x-generic
Exec="$helper" %f
EOF
  chmod 644 "$action" || return 1
  pnix_hook_ok "$(pnix_hook_msg hook.install.done \
    'Installed the Dolphin image clipboard action')"
}

post_install() {
  copy_image_deploy
}

post_upgrade() {
  copy_image_deploy
}

post_remove() {
  if [ "${PNIX_OWNED_CLEANUP:-0}" != "1" ]; then
    rm -f "$(copy_image_script)" "$(copy_image_action)"
  fi
  pnix_hook_ok "$(pnix_hook_msg hook.remove.done \
    'Removed the Dolphin image clipboard action')"
}

# shellcheck shell=bash
# ==============================================================================
# PNIX PROFILE HOOKS (copy-image-nemo)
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
# post_install/post_upgrade install the helper and the Nemo action.
# post_remove removes the action file and the helper.
# ==============================================================================

copy_image_script() {
  printf '%s\n' "${HOME}/.local/bin/pnix-copy-image-nemo"
}

copy_image_action() {
  printf '%s\n' "${HOME}/.local/share/nemo/actions/pnix-copy-image.nemo_action"
}

copy_image_deploy() {
  local src helper action
  src="${PNIX_PROFILE_DIR:-}/assets/pnix-copy-image-nemo"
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
  pnix_hook_ok "$(pnix_hook_msg hook.install.done \
    'Installed the Nemo image clipboard action')"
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
    'Removed the Nemo image clipboard action')"
}

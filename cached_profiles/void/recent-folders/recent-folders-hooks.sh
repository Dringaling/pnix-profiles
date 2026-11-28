# shellcheck shell=bash
# ==============================================================================
# PNIX PROFILE HOOKS (recent-folders)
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
# post_install/post_upgrade deploy the watcher and autostart entry.
# post_remove stops the watcher and removes its bookmarks.
# ==============================================================================

recent_script() {
  printf '%s\n' "${HOME}/.local/bin/pnix-recent-folders"
}

recent_autostart_file() {
  printf '%s\n' "${HOME}/.config/autostart/pnix-recent-folders.desktop"
}

recent_data_dir() {
  printf '%s\n' "${HOME}/.local/share/pnix/recent-folders"
}

recent_write_autostart() {
  local script="$1" desktop
  desktop="$(recent_autostart_file)"
  mkdir -p "$(dirname "$desktop")" || return 1
  cat > "$desktop" <<EOF
[Desktop Entry]
Type=Application
Name=pnix recent folders
Comment=Keep recent folder bookmarks up to date
Exec="$script" --daemon
Icon=folder-recent
Terminal=false
NoDisplay=true
X-GNOME-Autostart-enabled=true
EOF
  chmod 644 "$desktop" || return 1
}

recent_stop() {
  local pidfile pid
  pidfile="$(recent_data_dir)/daemon.pid"
  [ -f "$pidfile" ] || return 0
  pid="$(cat "$pidfile" 2> /dev/null || true)"
  case "$pid" in
    '' | *[!0-9]*) ;;
    *) kill "$pid" 2> /dev/null || true ;;
  esac
  rm -f "$pidfile"
}

recent_start() {
  local script="$1"
  [ -x "$script" ] || return 0
  if command -v setsid > /dev/null 2>&1; then
    setsid "$script" --daemon > /dev/null 2>&1 &
  else
    "$script" --daemon > /dev/null 2>&1 &
  fi
}

recent_deploy() {
  local src script
  src="${PNIX_PROFILE_DIR:-}/assets/pnix-recent-folders"
  script="$(recent_script)"
  if [ ! -f "$src" ]; then
    pnix_hook_error "$(pnix_hook_msg hook.asset.missing \
      'Missing profile asset: %s' "$src")"
    return 1
  fi
  install -Dm755 "$src" "$script" || return 1
  recent_write_autostart "$script" || return 1
  mkdir -p "$(recent_data_dir)" || return 1
  local rc=0
  "$script" --once || rc=$?
  if [ "$rc" -ne 0 ]; then
    pnix_hook_warn "$(pnix_hook_msg hook.update.failed \
      'Could not refresh recent folders: %s' "$rc")"
  fi
  pnix_hook_ok "$(pnix_hook_msg hook.install.done \
    'Installed the recent-folder watcher')"
}

post_install() {
  recent_deploy
}

post_upgrade() {
  local pidfile was_running=0
  pidfile="$(recent_data_dir)/daemon.pid"
  [ ! -f "$pidfile" ] || was_running=1
  recent_stop
  recent_deploy || return 1
  [ "$was_running" -eq 0 ] || recent_start "$(recent_script)"
}

post_remove() {
  local script
  script="$(recent_script)"
  recent_stop
  if [ -x "$script" ]; then
    "$script" --remove-bookmarks > /dev/null 2>&1 || true
  fi
  if [ "${PNIX_OWNED_CLEANUP:-0}" != "1" ]; then
    rm -f "$script" "$(recent_autostart_file)" "$(recent_data_dir)/00_Recent"
  fi
  pnix_hook_ok "$(pnix_hook_msg hook.remove.done \
    'Removed the recent-folder watcher')"
}

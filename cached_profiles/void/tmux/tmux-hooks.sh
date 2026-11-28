# ==============================================================================
# PNIX PROFILE HOOKS (tmux)
# ==============================================================================
# Sourced by the backend drivers after <name>.conf, only when the hook exists.
# Nạp bởi driver backend ngay sau <name>.conf, chỉ khi hook được định nghĩa.
#
# [settings]
#   Hooks run as the invoking user once the backend finished.
#   They see NAME, PKG_NAME and PKG_VERSION. A non-zero exit aborts the run.
#   Hook chạy bằng user đang gọi lệnh, sau khi backend xong. Hook thấy NAME,
#   PKG_NAME, PKG_VERSION. Exit code khác 0 sẽ dừng lệnh.
#
# [hooks]
#   post_install() asks once for the SSH authentication mode (Tailscale check,
#   Tailscale accept, or OpenSSH sshd), stores it under XDG state, writes
#   ~/.tmux.conf, appends a marked auto-attach menu block to the shell rc files
#   (unless TMUX_AUTO_ATTACH=false) and brings Tailscale online: enables the
#   runit service 'tailscaled', waits for its socket and joins the tailnet
#   (automatically when TAILSCALE_AUTHKEY is set).
#   post_upgrade() reuses the stored mode without prompting.
#   post_remove() removes what pnix wrote, restores the previous tmux.conf and
#   stops the tailscaled service. It keeps the SSH mode state and never stops
#   sshd. The tmux server is never killed and the tailnet state is kept.
#   post_install() hỏi một lần cách xác thực SSH (Tailscale check, Tailscale
#   accept, hoặc OpenSSH sshd), lưu vào XDG state, ghi ~/.tmux.conf, thêm khối
#   menu auto-attach có đánh dấu vào rc của shell (trừ khi
#   TMUX_AUTO_ATTACH=false) và bật Tailscale: bật service runit 'tailscaled',
#   chờ socket rồi vào tailnet (tự động nếu có TAILSCALE_AUTHKEY).
#   post_upgrade() dùng lại mode đã lưu, không hỏi. post_remove() xoá đúng phần
#   pnix ghi, khôi phục tmux.conf cũ và dừng service tailscaled; giữ state mode
#   và không tắt sshd. Không kill tmux server và không xoá trạng thái tailnet.
# ==============================================================================

TMUX_CONF_FILE="${HOME}/.tmux.conf"
TMUX_CONF_BACKUP="${HOME}/.tmux.conf.pnix-backup"
TMUX_CONF_MARKER="# >>> pnix tmux >>>"
TMUX_ATTACH_MARKER_START="# >>> pnix tmux auto-attach >>>"
TMUX_ATTACH_MARKER_END="# <<< pnix tmux auto-attach <<<"

TAILSCALE_SERVICE_DIR="/etc/sv/tailscaled"
TAILSCALE_SERVICE_LINK="/var/service/tailscaled"
TAILSCALE_SOCKET="/var/run/tailscale/tailscaled.sock"
SSHD_SERVICE_DIR="${SSHD_SERVICE_DIR:-/etc/sv/sshd}"
SSHD_SERVICE_LINK="${SSHD_SERVICE_LINK:-/var/service/sshd}"
TAILSCALE_SSH_AUTH_MODE=""

# ------------------------------------------------------------------------------
# tmux
# ------------------------------------------------------------------------------

# Copy a pre-existing user tmux.conf aside before pnix overwrites it.
tmux_backup_conf() {
  [ -f "${TMUX_CONF_FILE}" ] || return 0
  if grep -qF "${TMUX_CONF_MARKER}" "${TMUX_CONF_FILE}" 2> /dev/null; then
    return 0
  fi
  if [ -f "${TMUX_CONF_BACKUP}" ]; then
    echo "    ~/.tmux.conf.pnix-backup đã tồn tại, giữ nguyên bản sao lưu cũ."
    return 0
  fi
  cp -p "${TMUX_CONF_FILE}" "${TMUX_CONF_BACKUP}"
  echo "    Đã sao lưu ~/.tmux.conf -> ~/.tmux.conf.pnix-backup"
}

# Write the phone/remote-friendly tmux configuration.
tmux_write_conf() {
  cat > "${TMUX_CONF_FILE}" << 'EOF'
# >>> pnix tmux >>>
# Managed by the pnix profile "tmux". `pnix-remove tmux` deletes this file and
# restores ~/.tmux.conf.pnix-backup when one was saved.
# Được quản lý bởi profile pnix "tmux". `pnix-remove tmux` xoá file này và khôi
# phục ~/.tmux.conf.pnix-backup nếu có bản sao lưu.
# Sửa trực tiếp file này sẽ bị ghi đè ở lần cài lại; hãy sửa tmux-hooks.sh.

# --- Terminal ---------------------------------------------------------------
set -g default-terminal "tmux-256color"
set -ag terminal-overrides ",xterm*:Tc"
set -sg escape-time 10

# --- Điện thoại / Phone -----------------------------------------------------
# Tap để chọn pane, vuốt để scroll, copy sang clipboard của máy (OSC 52).
# Tap to focus a pane, swipe to scroll, copy to the device clipboard (OSC 52).
set -g mouse on
set -g set-clipboard on
set -g history-limit 50000
set -g focus-events on
set -g assume-paste-time 1

# Ctrl+a dễ bấm hơn Ctrl+b trên bàn phím ảo / easier than Ctrl+b on a phone.
unbind C-b
set -g prefix C-a
bind C-a send-prefix

# Cửa sổ và pane đánh số từ 1 / windows and panes start at 1.
set -g base-index 1
setw -g pane-base-index 1
set -g renumber-windows on

# --- Sống sót khi mất kết nối / Survive a dropped connection -----------------
# Server và mọi tiến trình bên trong vẫn chạy khi client SSH biến mất; kết nối
# lại bằng `tmux attach` là thấy nguyên màn hình cũ.
# The server and everything inside keep running when the SSH client vanishes;
# reconnecting with `tmux attach` brings the same screen back.
set -g destroy-unattached off
set -g detach-on-destroy off
set -g aggressive-resize on

# --- Thanh trạng thái / Status bar ------------------------------------------
set -g status-interval 5
set -g status-left-length 30
set -g status-style "bg=colour236,fg=colour250"
set -g status-left "#[fg=colour81,bold][#S] #[default]"
set -g status-right "#[fg=colour81]#H#[default] %H:%M %d-%m"
setw -g window-status-current-style "fg=colour81,bold"

# --- Phím tắt / Key bindings ------------------------------------------------
bind | split-window -h -c "#{pane_current_path}"
bind - split-window -v -c "#{pane_current_path}"
bind -r h select-pane -L
bind -r j select-pane -D
bind -r k select-pane -U
bind -r l select-pane -R
bind r source-file ~/.tmux.conf \; display-message "tmux.conf reloaded"

# Copy mode kiểu vi / vi-style copy mode.
setw -g mode-keys vi
bind -T copy-mode-vi v send -X begin-selection
bind -T copy-mode-vi y send -X copy-selection-and-cancel
bind -T copy-mode-vi MouseDragEnd1Pane send -X copy-selection-and-cancel
# <<< pnix tmux <<<
EOF
  echo "    Đã ghi ~/.tmux.conf"
}

# Append the auto-attach menu block to one shell rc file, replacing an old block.
tmux_enable_auto_attach() {
  local rc="${1:-}"
  local replaced=0
  [ -n "$rc" ] || return 0
  [ -f "$rc" ] || return 0
  if grep -qF "${TMUX_ATTACH_MARKER_START}" "$rc" 2> /dev/null; then
    replaced=1
    tmux_disable_auto_attach "$rc" > /dev/null
  fi
  if [ -s "$rc" ] && [ -n "$(tail -c1 "$rc")" ]; then
    echo "" >> "$rc"
  fi
  cat >> "$rc" << 'EOF'
# >>> pnix tmux auto-attach >>>
# SSH vào là thấy menu chọn phiên tmux; rớt mạng hay tắt app trên điện thoại
# cũng không mất việc đang chạy. Thoát khỏi tmux: Ctrl+a rồi d.
# SSH logins show a session menu; a dropped connection never kills the work.
if [ -z "${TMUX:-}" ] && [ -n "${SSH_CONNECTION:-}" ] && command -v tmux > /dev/null 2>&1; then
  case $- in
    *i*)
      __pnix_tmux_menu() {
        local list choice trimmed first selected i name created wins attached
        local user stamp new_name

        list="$(tmux list-sessions -F '#{session_created}	#{session_name}	#{session_windows}	#{session_attached}' 2> /dev/null | sort -rn)" || list=""

        user="$(id -un 2> /dev/null || printf '%s' "${USER:-user}")"
        user="${user:-user}"
        user="$(printf '%s' "$user" | tr -c 'A-Za-z0-9_-' '-')"
        stamp="$(date +%y%m%d-%H%M%S)"
        new_name="${user}-${stamp}"

        if [ -z "$list" ]; then
          exec tmux new-session -A -s "$new_name"
        fi

        printf '\n'
        i=0
        first=""
        while IFS='	' read -r created name wins attached; do
          i=$((i + 1))
          if [ "$i" -eq 1 ]; then
            first="$name"
          fi
          printf '  %d. %s\n' "$i" "$name"
          if [ "$attached" = "0" ]; then
            printf '     %s win | 0 attached (background)\n' "$wins"
          else
            printf '     %s win | %s attached\n' "$wins" "$attached"
          fi
        done <<< "$list"
        printf '\n'
        printf 'Select [1-%d], n = new, s = shell [1]: ' "$i"
        IFS= read -r choice || {
          printf '\n'
          return 0
        }
        trimmed="${choice#"${choice%%[![:space:]]*}"}"
        trimmed="${trimmed%"${trimmed##*[![:space:]]}"}"

        if [ -z "$choice" ]; then
          selected="$first"
        elif [ -z "$trimmed" ]; then
          printf 'Invalid session name: %s\n' "$choice"
          return 0
        elif [ -n "${trimmed##*[!0-9]*}" ]; then
          i=0
          selected=""
          while IFS='	' read -r created name wins attached; do
            i=$((i + 1))
            if [ "$i" -eq "$((10#$trimmed))" ]; then
              selected="$name"
            fi
          done <<< "$list"
          if [ -z "$selected" ]; then
            printf 'Invalid choice: %s\n' "$trimmed"
            return 0
          fi
        else
          case "$trimmed" in
            n|N)
              exec tmux new-session -A -s "$new_name"
              ;;
            s|S)
              return 0
              ;;
          esac
          case "$choice" in
            *[:.]* | *[[:cntrl:]]*)
              printf 'Invalid session name: %s\n' "$choice"
              return 0
              ;;
            *[![:space:]]*)
              exec tmux new-session -A -s "$choice"
              ;;
            *)
              printf 'Invalid session name: %s\n' "$choice"
              return 0
              ;;
          esac
        fi

        if [ -z "$selected" ]; then
          printf 'No session selected\n'
          return 0
        fi
        exec tmux attach-session -t "$selected"
      }
      __pnix_tmux_menu
      unset -f __pnix_tmux_menu 2> /dev/null || true
      ;;
  esac
fi
# <<< pnix tmux auto-attach <<<
EOF
  if [ "$replaced" -eq 1 ]; then
    echo "    Đã cập nhật auto-attach tmux trong ${rc}"
  else
    echo "    Đã thêm auto-attach tmux vào ${rc}"
  fi
}

# Remove the auto-attach block from one shell rc file, if it is present.
tmux_disable_auto_attach() {
  local rc="${1:-}"
  [ -n "$rc" ] || return 0
  [ -f "$rc" ] || return 0
  grep -qF "${TMUX_ATTACH_MARKER_START}" "$rc" 2> /dev/null || return 0
  sed -i "\|${TMUX_ATTACH_MARKER_START}|,\|${TMUX_ATTACH_MARKER_END}|d" "$rc"
  echo "    Đã gỡ auto-attach tmux khỏi ${rc}"
}

# ------------------------------------------------------------------------------
# Tailscale
# ------------------------------------------------------------------------------

# True when the daemon reports an established tailnet connection.
tailscale_is_connected() {
  tailscale status --json 2> /dev/null | grep -q '"BackendState": *"Running"'
}

# Enable (or verify) the runit service and wait for its socket.
tailscale_start_service() {
  if ! command -v tailscale > /dev/null 2>&1; then
    echo "    [WARN] Không thấy lệnh tailscale; bỏ qua cấu hình Tailscale." >&2
    return 0
  fi
  if [ ! -d "${TAILSCALE_SERVICE_DIR}" ]; then
    echo "    [WARN] Không thấy ${TAILSCALE_SERVICE_DIR}; bỏ qua cấu hình service." >&2
    return 0
  fi

  # Always refresh the link. A package update can create /etc/sv/tailscaled
  # after the link existed, and runsvdir may keep the old failed state until
  # the service directory entry changes.
  if elevate ln -sfn "${TAILSCALE_SERVICE_DIR}" "${TAILSCALE_SERVICE_LINK}"; then
    echo "    Đã bật service tailscaled (${TAILSCALE_SERVICE_LINK})."
  else
    echo "    [WARN] Không tạo được ${TAILSCALE_SERVICE_LINK}; bật service bằng tay." >&2
    return 0
  fi

  # runsvdir rescans periodically; retry sv up while waiting for the socket.
  local attempt=0
  while [ "$attempt" -lt 6 ]; do
    elevate sv up tailscaled > /dev/null 2>&1 || true
    if [ -S "${TAILSCALE_SOCKET}" ]; then
      return 0
    fi
    sleep 1
    attempt=$((attempt + 1))
  done
  while [ "$attempt" -lt 20 ]; do
    if [ -S "${TAILSCALE_SOCKET}" ]; then
      return 0
    fi
    sleep 0.5
    attempt=$((attempt + 1))
  done
  echo "    [WARN] tailscaled chưa mở socket ${TAILSCALE_SOCKET}." >&2
  echo "    [WARN] Thử: sudo sv status tailscaled; sudo sv up tailscaled; ls -l ${TAILSCALE_SERVICE_LINK}" >&2
  return 0
}

# ------------------------------------------------------------------------------
# SSH authentication mode
# ------------------------------------------------------------------------------

# Print the XDG state file holding the SSH authentication mode.
tailscale_ssh_auth_state_file() {
  local base
  if [ -n "${XDG_STATE_HOME:-}" ]; then
    base="$XDG_STATE_HOME"
  elif [ -n "${HOME:-}" ]; then
    base="${HOME}/.local/state"
  else
    return 1
  fi
  printf '%s\n' "${base}/pnix/tmux/ssh-auth-mode"
}

# Return 0 when the argument is one of the supported SSH authentication modes.
tailscale_ssh_auth_mode_valid() {
  case "${1:-}" in
    tailscale-check | tailscale-accept | sshd) return 0 ;;
  esac
  return 1
}

# Map the legacy TAILSCALE_SSH switch to a mode.
tailscale_ssh_auth_legacy_mode() {
  if [ "${TAILSCALE_SSH:-true}" = "false" ]; then
    printf 'sshd\n'
  else
    printf 'tailscale-check\n'
  fi
}

# Return 0 when TAILSCALE_SSH=false explicitly selected the legacy sshd mode.
tailscale_ssh_auth_legacy_explicit() {
  [ "${TAILSCALE_SSH:-true}" = "false" ]
}

# Read the saved mode; invalid or missing content yields an empty string.
tailscale_ssh_auth_read_state() {
  local file mode
  file="$(tailscale_ssh_auth_state_file)" || return 1
  [ -f "$file" ] || return 1
  mode="$(head -n 1 "$file" 2> /dev/null | tr -d '\r' | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')"
  tailscale_ssh_auth_mode_valid "$mode" || return 1
  printf '%s\n' "$mode"
}

# Persist the chosen mode with restrictive permissions.
tailscale_ssh_auth_write_state() {
  local mode="${1:-}" file dir
  tailscale_ssh_auth_mode_valid "$mode" || return 1
  file="$(tailscale_ssh_auth_state_file)" || return 1
  dir="$(dirname "$file")"
  if ! (
    umask 077
    mkdir -p "$dir" || exit 1
    printf '%s\n' "$mode" > "$file" || exit 1
  ); then
    pnix_hook_warn "$(pnix_hook_msg hook.tmux_ssh_state_write_failed 'Could not save the SSH authentication choice to %s.' "$file")"
    return 1
  fi
  return 0
}

# Show the mode menu and print the chosen mode. Returns 1 on cancel.
tailscale_ssh_auth_menu() {
  local default="${1:-tailscale-check}" header choice pick
  header="$(pnix_hook_msg hook.tmux_ssh_menu_header 'Choose SSH authentication (Enter keeps %s):' "$default")"
  choice="$(pnix_hook_menu --header "$header" -- \
    "$(pnix_hook_msg hook.tmux_ssh_menu_check '1. Tailscale SSH (check): needs internet, sessions may expire')" \
    "$(pnix_hook_msg hook.tmux_ssh_menu_accept '2. Tailscale SSH (accept): same tailnet joins directly, change the ACL')" \
    "$(pnix_hook_msg hook.tmux_ssh_menu_sshd '3. OpenSSH (sshd): key/password auth, Tailscale only provides the IP')")" || return 1
  pick="${choice%%[!0-9]*}"
  case "$pick" in
    1) printf 'tailscale-check\n' ;;
    2) printf 'tailscale-accept\n' ;;
    3) printf 'sshd\n' ;;
    *) return 1 ;;
  esac
}

# Resolve the mode for this run in TAILSCALE_SSH_AUTH_MODE.
tailscale_ssh_auth_select() {
  local state legacy mode file selected state_invalid=0
  state="$(tailscale_ssh_auth_read_state 2> /dev/null || true)"
  if [ -n "$state" ]; then
    TAILSCALE_SSH_AUTH_MODE="$state"
    pnix_hook_info "$(pnix_hook_msg hook.tmux_ssh_mode_current 'Using SSH authentication mode: %s' "$state")"
    return 0
  fi

  file="$(tailscale_ssh_auth_state_file 2> /dev/null || true)"
  if [ -n "$file" ] && [ -f "$file" ]; then
    state_invalid=1
    pnix_hook_warn "$(pnix_hook_msg hook.tmux_ssh_state_invalid 'Invalid SSH authentication state in %s; using the previous choice or the default.' "$file")"
  fi

  legacy="$(tailscale_ssh_auth_legacy_mode)"
  mode="$legacy"

  if declare -F pnix_hook_assume_no > /dev/null 2>&1 && pnix_hook_assume_no; then
    :
  elif declare -F pnix_hook_assume_yes > /dev/null 2>&1 && pnix_hook_assume_yes; then
    if ! tailscale_ssh_auth_legacy_explicit && [ "$state_invalid" -eq 0 ]; then
      tailscale_ssh_auth_write_state "$mode" || true
    fi
  elif declare -F pnix_hook_interactive > /dev/null 2>&1 && ! pnix_hook_interactive; then
    :
  elif selected="$(tailscale_ssh_auth_menu "$legacy")"; then
    mode="$selected"
    tailscale_ssh_auth_write_state "$mode" || true
  fi

  TAILSCALE_SSH_AUTH_MODE="$mode"
  pnix_hook_info "$(pnix_hook_msg hook.tmux_ssh_mode_current 'Using SSH authentication mode: %s' "$mode")"
  return 0
}

# Join the tailnet with the selected mode, or explain the manual steps.
tailscale_connect() {
  local mode="${1:-tailscale-check}"
  local authkey="${TAILSCALE_AUTHKEY:-}"
  local ssh_enabled=true
  local args=()
  local hint="sudo tailscale up"
  local retry_hint="sudo tailscale up --authkey=<key>"

  if [ "$mode" = "sshd" ]; then
    ssh_enabled=false
  fi
  if [ "$ssh_enabled" = true ]; then
    args+=(--ssh)
    hint="${hint} --ssh"
    retry_hint="${retry_hint} --ssh"
  fi

  if tailscale_is_connected; then
    if [ "$ssh_enabled" = true ]; then
      elevate tailscale set --ssh > /dev/null 2>&1 || true
    else
      elevate tailscale set --ssh=false > /dev/null 2>&1 || true
    fi
    echo "    Tailscale đã kết nối tailnet."
    return 0
  fi

  if [ -n "$authkey" ]; then
    echo "    Đang đăng nhập tailnet bằng auth key..."
    if [ -n "${TAILSCALE_HOSTNAME:-}" ]; then
      args+=(--hostname "${TAILSCALE_HOSTNAME}")
    fi
    elevate tailscale up --authkey "$authkey" "${args[@]}" || true
    if [ "$ssh_enabled" = false ]; then
      elevate tailscale set --ssh=false > /dev/null 2>&1 || true
    fi
    if tailscale_is_connected; then
      echo "    Đã kết nối tailnet."
      return 0
    fi
    echo "    [WARN] Chưa kết nối được tailnet; thử lại bằng tay:" >&2
    echo "      ${retry_hint} --reset" >&2
    return 0
  fi

  if [ "$ssh_enabled" = true ]; then
    echo "    Chưa kết nối tailnet. Chạy lệnh sau rồi mở URL vừa in để xác thực:"
    echo "      ${hint}"
    echo "    Tự động hoàn toàn: đặt TAILSCALE_AUTHKEY trong profile hoặc biến môi trường."
  else
    pnix_hook_info "$(pnix_hook_msg hook.tmux_ssh_sshd_offline 'Not connected to the tailnet. Run: sudo tailscale up; sudo tailscale set --ssh=false')"
  fi
}

# Print mode-specific guidance after Tailscale and sshd are configured.
tailscale_ssh_auth_notes() {
  case "${1:-tailscale-check}" in
    tailscale-check)
      pnix_hook_info "$(pnix_hook_msg hook.tmux_ssh_check_note 'Tailscale SSH (check) may ask you to re-authenticate when the session expires.')"
      ;;
    tailscale-accept)
      pnix_hook_info "$(pnix_hook_msg hook.tmux_ssh_accept_acl 'Change the "ssh" rule in the Tailscale ACL to action: accept for the right src/dst/users.')"
      pnix_hook_warn "$(pnix_hook_msg hook.tmux_ssh_accept_warn 'If the ACL still says check, Tailscale will keep asking for authentication.')"
      ;;
    sshd)
      pnix_hook_info "$(pnix_hook_msg hook.tmux_ssh_sshd_note 'sshd authenticates with keys/passwords; Tailscale only provides the 100.x.y.z address.')"
      ;;
  esac
}

# Enable the runit sshd service, warning instead of failing the install.
sshd_start_service() {
  local dir="${SSHD_SERVICE_DIR:-/etc/sv/sshd}"
  local link="${SSHD_SERVICE_LINK:-/var/service/sshd}"
  if [ ! -d "$dir" ]; then
    pnix_hook_warn "$(pnix_hook_msg hook.tmux_sshd_service_missing 'Service directory %s is missing; install the openssh package and run again.' "$dir")"
    return 0
  fi
  if elevate ln -sfn "$dir" "$link"; then
    pnix_hook_info "$(pnix_hook_msg hook.tmux_sshd_enabled 'Enabled the sshd service (%s).' "$link")"
  else
    pnix_hook_warn "$(pnix_hook_msg hook.tmux_sshd_link_failed 'Could not create %s; enable sshd manually.' "$link")"
    return 0
  fi
  if ! elevate sv up sshd > /dev/null 2>&1; then
    pnix_hook_warn "$(pnix_hook_msg hook.tmux_sshd_up_failed 'Could not start sshd; check: sudo sv status sshd')"
  fi
}

# Print the tailnet address and a ready-to-paste SSH client block.
tailscale_show_address() {
  local mode="${1:-tailscale-check}"
  local ip user host
  user="$(id -un)"
  host="$(hostname 2> /dev/null || echo linux)"
  ip="$(tailscale ip -4 2> /dev/null | head -n 1 || true)"
  if [ -n "$ip" ]; then
    echo "    IP Tailscale: ${ip}"
    echo "    Từ điện thoại (đã cài Tailscale): ssh ${user}@${ip}"
    echo "    ~/.ssh/config trên thiết bị điều khiển:"
    echo "      Host ${host}"
    echo "          HostName ${ip}"
    echo "          User ${user}"
    echo "          Port 22"
    if [ "$mode" = "sshd" ]; then
      pnix_hook_info "$(pnix_hook_msg hook.tmux_ssh_sshd_client 'sshd authenticates this connection; add a key with: ssh-copy-id %s' "${user}@${ip}")"
    else
      pnix_hook_info "$(pnix_hook_msg hook.tmux_ssh_tailscale_client 'Tailscale SSH authenticates this connection; no SSH key needed.')"
    fi
  else
    echo "    Xem IP sau khi đăng nhập: tailscale ip -4"
  fi
}

# Install the Tailscale login helper and its desktop/autostart entries.
tailscale_login_install() {
  local src bin desktop autostart days
  src="${PNIX_PROFILE_DIR:-}/assets/pnix-tailscale-login"
  bin="${TAILSCALE_LOGIN_BIN:-${HOME}/.local/bin/pnix-tailscale-login}"
  desktop="${TAILSCALE_LOGIN_DESKTOP:-${HOME}/.local/share/applications/pnix-tailscale-login.desktop}"
  autostart="${TAILSCALE_LOGIN_AUTOSTART:-${HOME}/.config/autostart/pnix-tailscale-login.desktop}"
  days="${TAILSCALE_KEY_WARN_DAYS:-7}"
  case "$days" in
    '' | *[!0-9]*) days=7 ;;
  esac

  if [ ! -f "$src" ]; then
    echo "    [WARN] Không thấy asset ${src}; bỏ qua Tailscale Login." >&2
    return 0
  fi
  if ! install -Dm755 "$src" "$bin"; then
    echo "    [WARN] Không ghi được ${bin}; bỏ qua Tailscale Login." >&2
    return 0
  fi
  mkdir -p "$(dirname "$desktop")" "$(dirname "$autostart")" || return 0
  cat > "$desktop" << EOF
[Desktop Entry]
Type=Application
Name=Tailscale Login (pnix)
Comment=Kiểm tra và đăng nhập lại Tailscale khi cần
Exec=env TAILSCALE_KEY_WARN_DAYS=${days} "${bin}" --interactive
Terminal=true
Icon=network-vpn
Categories=Network;Security;
StartupNotify=true
EOF
  chmod 644 "$desktop" || true
  cat > "$autostart" << EOF
[Desktop Entry]
Type=Application
Name=pnix Tailscale Login Check
Comment=Kiểm tra Tailscale khi đăng nhập; chỉ báo khi cần đăng nhập lại
Exec=env TAILSCALE_KEY_WARN_DAYS=${days} "${bin}" --autostart
Terminal=false
NoDisplay=true
X-GNOME-Autostart-enabled=true
X-GNOME-Autostart-Delay=5
EOF
  chmod 644 "$autostart" || true

  if command -v update-desktop-database > /dev/null 2>&1; then
    update-desktop-database "$(dirname "$desktop")" > /dev/null 2>&1 || true
  fi
  if command -v notify-send > /dev/null 2>&1; then
    notify-send -a pnix -i network-vpn "pnix tmux" \
      "Đã thêm 'Tailscale Login' vào menu ứng dụng." > /dev/null 2>&1 || true
  fi
  echo "    Đã tạo menu 'Tailscale Login' (${desktop})."
  echo "    Đã bật kiểm tra Tailscale lúc đăng nhập (${autostart})."
}

# Remove the login helper unless pnix-remove will clean OWNED_PATHS itself.
tailscale_login_remove() {
  [ "${PNIX_OWNED_CLEANUP:-0}" = "1" ] && return 0
  rm -f \
    "${TAILSCALE_LOGIN_BIN:-${HOME}/.local/bin/pnix-tailscale-login}" \
    "${TAILSCALE_LOGIN_DESKTOP:-${HOME}/.local/share/applications/pnix-tailscale-login.desktop}" \
    "${TAILSCALE_LOGIN_AUTOSTART:-${HOME}/.config/autostart/pnix-tailscale-login.desktop}"
}

tmux_apply_setup() {
  tmux_backup_conf
  tmux_write_conf

  if [ "${TMUX_AUTO_ATTACH:-true}" = "false" ]; then
    tmux_disable_auto_attach "${HOME}/.bashrc"
    tmux_disable_auto_attach "${HOME}/.zshrc"
    echo "    Bỏ qua auto-attach (TMUX_AUTO_ATTACH=false); dùng 'tmux attach' thủ công."
  else
    tmux_enable_auto_attach "${HOME}/.bashrc"
    tmux_enable_auto_attach "${HOME}/.zshrc"
  fi

  tailscale_login_install
  tailscale_start_service
  tailscale_ssh_auth_select
  tailscale_connect "$TAILSCALE_SSH_AUTH_MODE"
  if [ "$TAILSCALE_SSH_AUTH_MODE" = "sshd" ]; then
    sshd_start_service
  fi
  tailscale_ssh_auth_notes "$TAILSCALE_SSH_AUTH_MODE"
  tailscale_show_address "$TAILSCALE_SSH_AUTH_MODE"

  echo "    tmux: 'tmux ls' xem phiên | 'tmux attach -t <tên>' vào lại | 'tmux new -s <tên>' tạo mới | thoát Ctrl+a d"
}

post_install() {
  echo "--> POST_INSTALL ${PKG_NAME}"
  tmux_apply_setup
}

post_upgrade() {
  echo "--> POST_UPGRADE ${PKG_NAME}"
  tmux_apply_setup
}

post_remove() {
  echo "--> POST_REMOVE ${PKG_NAME}"

  if [ -f "${TMUX_CONF_FILE}" ] && grep -qF "${TMUX_CONF_MARKER}" "${TMUX_CONF_FILE}" 2> /dev/null; then
    rm -f "${TMUX_CONF_FILE}"
    echo "    Đã xoá ~/.tmux.conf do pnix tạo."
  fi
  if [ -f "${TMUX_CONF_BACKUP}" ]; then
    mv -f "${TMUX_CONF_BACKUP}" "${TMUX_CONF_FILE}"
    echo "    Đã khôi phục ~/.tmux.conf từ bản sao lưu."
  fi

  tmux_disable_auto_attach "${HOME}/.bashrc"
  tmux_disable_auto_attach "${HOME}/.zshrc"

  tailscale_login_remove

  if [ -L "${TAILSCALE_SERVICE_LINK}" ]; then
    elevate sv down tailscaled > /dev/null 2>&1 || true
    if elevate rm -f "${TAILSCALE_SERVICE_LINK}"; then
      echo "    Đã tắt và gỡ service tailscaled."
    else
      echo "    [WARN] Không gỡ được ${TAILSCALE_SERVICE_LINK}." >&2
    fi
  fi

  echo "    tmux server không bị kill; session đang chạy vẫn sống."
  echo "    Trạng thái tailnet vẫn còn ở /var/lib/tailscale; 'sudo tailscale logout' để xoá thiết bị."
}

# ==============================================================================
# PNIX PROFILE HOOKS (fcitx5-ngosen)
# ==============================================================================
# [settings]
# Sourced by the backend driver as the invoking user. Use pnix_hook_* helpers
# (see docs/hooks-guide.en.md). Optional messages: <name>-hooks.<lang>.log.
#
# [hooks]
# Define only what this profile needs; delete the rest.
# ==============================================================================

# Runs before a fresh package installation.
# Chạy trước khi cài mới gói.
pre_install() {
  pnix_hook_info "Preparing ${PKG_NAME}..."

  local void_dir="$HOME/void-packages"
  local pkg_dir="$void_dir/srcpkgs/fcitx5-ngosen"
  local tmp_dir
  tmp_dir=$(mktemp -d) || return 1

  if [ ! -d "$void_dir/.git" ]; then
    git clone --depth 1 https://github.com/void-linux/void-packages.git "$void_dir"
  fi

  rm -rf "$pkg_dir"

  if git clone --depth 1 https://github.com/Dringaling/void-templates.git "$tmp_dir"; then
    mv "$tmp_dir/fcitx5-ngosen" "$pkg_dir"
  fi

  rm -rf "$tmp_dir"
}

# Runs before upgrading or reinstalling an already installed profile.
# Chạy trước khi nâng cấp hoặc cài lại profile đã có.
# pre_upgrade() {
#   pnix_hook_info "Preparing upgrade for ${PKG_NAME}..."
# }

# Runs before removing the metapackage; non-zero exit aborts removal.
# Chạy trước khi gỡ metapackage; thoát khác 0 sẽ hủy quá trình gỡ.
# pre_remove() {
#   pnix_hook_info "Preparing removal for ${PKG_NAME}..."
# }

clean_empty_lines() {
  local file="$1"
  [ -f "$file" ] || return 0

  local tmp_file
  tmp_file="$(mktemp)"

  awk '
    NF {
      if (printed) {
        if (blank) print ""
        print
      } else {
        print
        printed = 1
      }
      blank = 0
      next
    }
    { blank = 1 }
    END { if (printed) print "" }
  ' "$file" > "$tmp_file" && mv "$tmp_file" "$file"
}

add_fcitx5_env_block() {
  local target_file="$1"

  if [ -z "$target_file" ]; then
    echo "Error: Please provide a target profile file path." >&2
    return 0
  fi

  case "$target_file" in
    /*) ;;
    *) target_file="${HOME}/${target_file}" ;;
  esac

  echo "--> Adding environment variables block to ${target_file}..."

  if ! grep -q "^# >>> fcitx5-ngosen configuration >>>$" "$target_file" 2> /dev/null; then
    cat << 'EOF' >> "$target_file"

# >>> fcitx5-ngosen configuration >>>
# Evaluate at login: export only on non-Wayland sessions and if not already set by another tool
if [ "${XDG_SESSION_TYPE:-}" != "wayland" ] && [ -z "${WAYLAND_DISPLAY:-}" ]; then
  [ -z "${GTK_IM_MODULE:-}" ] && export GTK_IM_MODULE=fcitx
  [ -z "${QT_IM_MODULE:-}" ] && export QT_IM_MODULE=fcitx
  [ -z "${XMODIFIERS:-}" ] && export XMODIFIERS=@im=fcitx
  [ -z "${SDL_IM_MODULE:-}" ] && export SDL_IM_MODULE=fcitx
  [ -z "${GLFW_IM_MODULE:-}" ] && export GLFW_IM_MODULE=ibus
fi
# <<< fcitx5-ngosen configuration <<<

EOF
    echo "    Added fcitx5-ngosen configuration block to ${target_file}."
  else
    echo "    fcitx5-ngosen configuration block already exists in ${target_file}, skipping."
  fi
}
# Runs after a fresh installation succeeds.
# Chạy sau khi cài mới thành công.
post_install() {
  pnix_hook_info "Configured ${PKG_NAME}."

  local xprofile_file="${HOME}/.xprofile"
  local xinit_file="${HOME}/.xinitrc"

  echo "--> 3. Configuring fcitx5-ngosen for X11 environment variables..."
  add_fcitx5_env_block "$xprofile_file"

  if [ -f "$xinit_file" ]; then
    if grep -q "^exec " "$xinit_file"; then
      local tmp_xinit exec_line
      tmp_xinit="$(mktemp)"
      exec_line=$(grep -n "^exec " "$xinit_file" | head -n 1 | cut -d: -f1)

      if [ "$exec_line" -gt 1 ]; then
        head -n $((exec_line - 1)) "$xinit_file" > "$tmp_xinit"
      fi

      add_fcitx5_env_block "$tmp_xinit"
      tail -n +"$exec_line" "$xinit_file" >> "$tmp_xinit"
      mv "$tmp_xinit" "$xinit_file"
    else
      add_fcitx5_env_block "$xinit_file"
    fi
  fi

  echo "==> Setup complete! Log out or reboot to activate the input method."
}

# Runs on upgrade before post_upgrade when OWNED_PATHS entries are pruned.
# Chạy lúc nâng cấp (trước post_upgrade) khi có đường dẫn OWNED_PATHS bị rút khỏi manifest.
# prune() {
#   pnix_hook_info "Pruned obsolete files for ${PKG_NAME}."
# }

# Runs after an upgrade or reinstall succeeds.
# Chạy sau khi nâng cấp hoặc cài lại thành công.
# post_upgrade() {
#   pnix_hook_info "Updated ${PKG_NAME}."
# }

# Runs after the metapackage is removed.
# Chạy sau khi gỡ metapackage.
post_remove() {
  pnix_hook_info "Cleaned up ${PKG_NAME}."

  local profile_file="${HOME}/.xprofile"
  local xinit_file="${HOME}/.xinitrc"

  if [ -f "$profile_file" ]; then
    sed -i '/^# >>> fcitx5-ngosen configuration >>>$/,/^# <<< fcitx5-ngosen configuration <<</d' "$profile_file"
    clean_empty_lines "$profile_file"
    if ! grep -q '[^[:space:]]' "$profile_file"; then
      rm -f "$profile_file"
    fi
  fi

  if [ -f "$xinit_file" ]; then
    sed -i '/^# >>> fcitx5-ngosen configuration >>>$/,/^# <<< fcitx5-ngosen configuration <<</d' "$xinit_file"
    clean_empty_lines "$xinit_file"
    if ! grep -q '[^[:space:]]' "$xinit_file"; then
      rm -f "$xinit_file"
    fi
  fi
}

# Runs on driver exit (success, failure, or skip); must not prompt, failures only warn.
# Chạy khi driver kết thúc (thành công, lỗi hoặc bỏ qua); không được hỏi, lỗi chỉ cảnh báo.
# final_cleanup() {
#   pnix_hook_info "Finalizing (${PNIX_HOOK_RESULT:-unknown})."
# }

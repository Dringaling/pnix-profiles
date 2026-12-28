# Hooks for the fcitx5-lotus profile (sourced by the backend drivers).
#
# [settings]
# Hooks run as the invoking user after the backend finished. They see NAME,
# PKG_NAME and PKG_VERSION. A non-zero exit aborts the run.
#
# [hooks]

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

  if ! grep -q "^# >>> fcitx5-lotus configuration >>>$" "$target_file" 2> /dev/null; then
    cat << 'EOF' >> "$target_file"

# >>> fcitx5-lotus configuration >>>
# Evaluate at login: export only on non-Wayland sessions and if not already set by another tool
if [ "${XDG_SESSION_TYPE:-}" != "wayland" ] && [ -z "${WAYLAND_DISPLAY:-}" ]; then
  [ -z "${GTK_IM_MODULE:-}" ] && export GTK_IM_MODULE=fcitx
  [ -z "${QT_IM_MODULE:-}" ] && export QT_IM_MODULE=fcitx
  [ -z "${XMODIFIERS:-}" ] && export XMODIFIERS=@im=fcitx
  [ -z "${SDL_IM_MODULE:-}" ] && export SDL_IM_MODULE=fcitx
  [ -z "${GLFW_IM_MODULE:-}" ] && export GLFW_IM_MODULE=ibus
fi
# <<< fcitx5-lotus configuration <<<

EOF
    echo "    Added fcitx5-lotus configuration block to ${target_file}."
  else
    echo "    fcitx5-lotus configuration block already exists in ${target_file}, skipping."
  fi
}


post_install() {
  pnix_hook_info "Configured ${PKG_NAME}."

  local user_name
  user_name="$(whoami)"
  local user_sv="/etc/sv/fcitx5-lotus.${user_name}"
  local xprofile_file="${HOME}/.xprofile"
  local xinit_file="${HOME}/.xinitrc"

  echo "--> 1. Loading and configuring persistent uinput kernel module..."
  sudo modprobe uinput
  echo "uinput" | sudo tee /etc/modules-load.d/uinput-fcitx5-lotus.conf > /dev/null

  echo "--> 2. Setting up runit service for user ${user_name}..."
  if [ ! -d "$user_sv" ]; then
    sudo cp -r /usr/share/examples/sv/fcitx5-lotus "$user_sv"
  fi

  if [ ! -L "/var/service/fcitx5-lotus.${user_name}" ]; then
    sudo ln -s "$user_sv" /var/service/
  fi

  echo "--> 3. Configuring fcitx5-lotus for X11 environment variables..."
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

post_remove() {
  pnix_hook_info "Cleaned up ${PKG_NAME}."

  local user_name
  user_name="$(whoami)"
  local profile_file="${HOME}/.xprofile"
  local xinit_file="${HOME}/.xinitrc"

  echo "--> 1. Stopping and removing runit service..."
  sudo rm -f "/var/service/fcitx5-lotus.$(whoami)"
  sudo rm -rf "/etc/sv/fcitx5-lotus.$(whoami)"

  echo "--> 2. Removing uinput module auto-load configuration..."
  sudo rm -f "/etc/modules-load.d/uinput-fcitx5-lotus.conf"

  echo "--> 3. Removing fcitx5-lotus for X11 environment variables..."

  if [ -f "$profile_file" ]; then
    sed -i '/^# >>> fcitx5-lotus configuration >>>$/,/^# <<< fcitx5-lotus configuration <<</d' "$profile_file"
    clean_empty_lines "$profile_file"
    if ! grep -q '[^[:space:]]' "$profile_file"; then
      rm -f "$profile_file"
    fi
  fi

  if [ -f "$xinit_file" ]; then
    sed -i '/^# >>> fcitx5-lotus configuration >>>$/,/^# <<< fcitx5-lotus configuration <<</d' "$xinit_file"
    clean_empty_lines "$xinit_file"
    if ! grep -q '[^[:space:]]' "$xinit_file"; then
      rm -f "$xinit_file"
    fi
  fi

  echo "--> 4. Cleaning up VUR repository RSA key..."
  local key_file
  key_file=$(grep -l "osowoso" /var/db/xbps/keys/* 2> /dev/null || true)
  if [ -n "$key_file" ]; then
    sudo rm -f "$key_file"
    echo "    Removed key: $key_file"
  fi

  echo "==> Cleanup complete!"
}

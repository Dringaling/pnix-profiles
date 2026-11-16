# shellcheck shell=bash
# ==============================================================================
# PNIX PROFILE HOOKS (xfce)
# ==============================================================================
# Sourced by the backend drivers after <name>.conf, only when the hook exists.
# Nạp bởi driver backend ngay sau <name>.conf, chỉ khi hook được định nghĩa.
#
# [settings]
#   Hooks run as the invoking user once the backend finished. They see NAME,
#   PKG_NAME and PKG_VERSION. A non-zero exit aborts the run.
#   Hook chạy bằng user đang gọi lệnh, sau khi backend xong. Hook thấy NAME,
#   PKG_NAME, PKG_VERSION. Exit code khác 0 sẽ dừng lệnh.
#
# [hooks]
#   Define only what this profile needs; delete the rest. Keep the logic here
#   (not in <name>.conf) so it can be shellchecked and tested on its own.
#   Chỉ giữ hook cần dùng; phần còn lại có thể xoá. Logic nằm ở đây (không phải
#   <name>.conf) để shellcheck và kiểm thử độc lập.
# ==============================================================================

# Ask before changing the user's desktop. Enter = yes (the hook's default).
xfce_confirm() {
  local prompt="$1" answer=""
  if [ "${PNIX_NO_PROMPT:-0}" = "1" ]; then
    return 0
  fi
  if [ "${PNIX_ASSUME_TTY:-0}" != "1" ] && [ ! -t 0 ]; then
    return 0
  fi
  printf '%s [Y/n] ' "$prompt"
  read -r answer || answer=""
  case "$answer" in
    [nN]*) return 1 ;;
    *) return 0 ;;
  esac
}

get_existing_action_id() {
  local pattern="$1"
  awk -v pat="$pattern" '
    /<action>/ { act=1; id=""; content="" }
    act {
      content = content $0 "\n"
      if ($0 ~ /<unique-id>.*<\/unique-id>/) {
        sub(/.*<unique-id>/, "", $0)
        sub(/<\/unique-id>.*/, "", $0)
        id = $0
      }
    }
    /<\/action>/ {
      if (act && index(content, pat) > 0) {
        print id
        exit
      }
      act=0
    }
  ' "$UCA_FILE"
}

set_shortcut() {
  local action_id="$1"
  local accel="$2"

  touch "$ACCELS_FILE"
  cp "$ACCELS_FILE" "$ACCELS_FILE.bak"
  sed -i "/uca-action-$action_id/d" "$ACCELS_FILE"
  printf '(gtk_accel_path "<Actions>/ThunarActions/uca-action-%s" "%s")\n' \
    "$action_id" "$accel" >> "$ACCELS_FILE"
  echo "    -> Đã ghi phím tắt '$accel' vào accels.scm"
}

add_thunar_action() {
  local name="$1"
  local cmd="$2"
  local desc="$3"
  local icon="$4"
  local accel="$5"
  local check_pattern="$6"
  local action_id

  action_id="$(get_existing_action_id "$check_pattern")"

  if [ -z "$action_id" ]; then
    xfce_confirm "Tạo action '$name' và gán phím tắt '$accel'?" || {
      echo "    -> Bỏ qua action '$name'."
      return 0
    }
    action_id="$(date +%s%6N)-$RANDOM"
    echo "[+] Tạo mới action: $name (ID: $action_id)"

    cp "$UCA_FILE" "$UCA_FILE.bak"
    sed -i '/<\/actions>/d' "$UCA_FILE"
    cat << EOF >> "$UCA_FILE"
<action>
	<icon>$icon</icon>
	<name>$name</name>
	<submenu></submenu>
	<unique-id>$action_id</unique-id>
	<command>$cmd</command>
	<description>$desc</description>
	<range>*</range>
	<patterns>*</patterns>
	<directories/>
</action>
</actions>
EOF
    set_shortcut "$action_id" "$accel"
  else
    echo "[!] Action '$name' đã tồn tại (ID: $action_id)."
    xfce_confirm "Gán/cập nhật phím tắt '$accel' cho action này?" || {
      echo "    -> Bỏ qua gán phím tắt."
      return 0
    }
    set_shortcut "$action_id" "$accel"
  fi
}

setup_thunar_actions() {
  if ! command -v thunar > /dev/null 2>&1; then
    echo "--> Không có Thunar; bỏ qua custom actions."
    return 0
  fi

  thunar -q 2> /dev/null || true
  if command -v pgrep > /dev/null 2>&1; then
    for _ in $(seq 1 50); do
      pgrep -u "$UID" -x thunar > /dev/null 2>&1 || break
      sleep 0.1
    done
  fi

  CONFIG_DIR="$HOME/.config/Thunar"
  UCA_FILE="$CONFIG_DIR/uca.xml"
  ACCELS_FILE="$CONFIG_DIR/accels.scm"
  mkdir -p "$CONFIG_DIR"

  if [ ! -f "$UCA_FILE" ]; then
    cat << EOF > "$UCA_FILE"
<?xml version="1.0" encoding="UTF-8"?>
<actions>
</actions>
EOF
  fi

  # 1. "Open Terminal Here" -> Alt+T (prompt, Enter = yes).
  add_thunar_action \
    "Open Terminal Here" \
    "exo-open --working-directory %f --launch TerminalEmulator" \
    "Open a terminal in the current directory" \
    "utilities-terminal" \
    "<Alt>t" \
    "exo-open --working-directory %f --launch TerminalEmulator"

  add_thunar_action \
    "Scan with gdu" \
    "exo-open --working-directory %f --launch TerminalEmulator gdu" \
    "Scan directory sizes with gdu" \
    "drive-harddisk" \
    "<Primary>space" \
    "launch TerminalEmulator gdu"

  add_thunar_action \
    "Scan with Filelight" \
    "filelight %f" \
    "Visualize directory sizes with Filelight" \
    "filelight" \
    "<Primary><Alt>space" \
    "filelight %f"
}

xfce_panel_plugin_id() {
  local wanted="$1"
  xfconf-query -c xfce4-panel -p /plugins -l -v 2> /dev/null \
    | awk -v want="$wanted" '$2 == want { print $1; exit }' || true
}

setup_xfce_panel() {
  if ! command -v xfconf-query > /dev/null 2>&1; then
    echo "--> Không có xfconf-query; bỏ qua cấu hình panel."
    return 0
  fi

  local plugin changed=0

  # 2. Tắt group các cửa sổ trên tasklist.
  plugin="$(xfce_panel_plugin_id tasklist)"
  if [ -n "$plugin" ]; then
    if xfce_confirm "Tắt group icon trên tasklist (${plugin}/grouping = 0)?"; then
      if xfconf-query -c xfce4-panel -p "${plugin}/grouping" > /dev/null 2>&1; then
        xfconf-query -c xfce4-panel -p "${plugin}/grouping" -s 0 || {
          echo "    -> Không đặt được ${plugin}/grouping"
          return 0
        }
      else
        xfconf-query -c xfce4-panel -p "${plugin}/grouping" -n -t int -s 0 || {
          echo "    -> Không tạo được ${plugin}/grouping"
          return 0
        }
      fi
      changed=1
      echo "    -> Đã đặt ${plugin}/grouping = 0"
    fi
  else
    echo "--> Không tìm thấy tasklist; bỏ qua grouping."
  fi

  # 3. Super_L mở whiskermenu. Không dùng <Super>Left vì xfwm4 đã dùng cho tiling.
  if xfce_confirm "Gán phím Super_L để mở whiskermenu?"; then
    if xfconf-query -c xfce4-keyboard-shortcuts -p /commands/custom/Super_L > /dev/null 2>&1; then
      xfconf-query -c xfce4-keyboard-shortcuts -p /commands/custom/Super_L \
        -s "xfce4-popup-whiskermenu" || {
        echo "    -> Không gán được Super_L"
        return 0
      }
    else
      xfconf-query -c xfce4-keyboard-shortcuts -p /commands/custom/Super_L \
        -n -t string -s "xfce4-popup-whiskermenu" || {
        echo "    -> Không tạo được Super_L"
        return 0
      }
    fi
    changed=1
    echo "    -> Đã gán Super_L = xfce4-popup-whiskermenu"
  fi

  # 4. Thay applicationsmenu bằng whiskermenu nếu panel còn menu mặc định.
  plugin="$(xfce_panel_plugin_id applicationsmenu)"
  if [ -n "$plugin" ]; then
    if xfce_confirm "Thay menu mặc định (${plugin}) bằng whiskermenu?"; then
      if ! xfconf-query -c xfce4-panel -p "$plugin" -s whiskermenu; then
        echo "    -> Không thay được ${plugin} bằng whiskermenu"
        return 0
      fi
      changed=1
      echo "    -> Đã thay ${plugin} bằng whiskermenu"
    fi
  else
    plugin="$(xfce_panel_plugin_id whiskermenu)"
    if [ -z "$plugin" ]; then
      echo "--> Không có applicationsmenu/whiskermenu; hãy thêm whiskermenu thủ công trong Panel > Add New Items."
    fi
  fi

  if [ "$changed" -eq 1 ] && command -v xfce4-panel > /dev/null 2>&1; then
    xfce4-panel -r > /dev/null 2>&1 || true
  fi
}

post_install() {
  echo "--> POST_INSTALL ${PKG_NAME}"
  setup_thunar_actions
  setup_xfce_panel
}

# post_remove() {
#   echo "--> POST_REMOVE ${PKG_NAME}"
# }

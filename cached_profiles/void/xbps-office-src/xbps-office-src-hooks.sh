# ==============================================================================
# PNIX PROFILE HOOKS (xbps-office-src)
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
#   Define only what this profile needs; delete the rest. Keep the logic here
#   (not in <name>.conf) so it can be shellchecked and tested on its own.
#   Chỉ giữ hook cần dùng; phần còn lại có thể xoá. Logic nằm ở đây (không phải
#   <name>.conf) để shellcheck và kiểm thử độc lập.
# ==============================================================================

FONT_BASE_DIR="/usr/local/share/fonts"
TARGET_DIR="${FONT_BASE_DIR}/wps-19-missing"

post_install() {
  echo "--> POST_INSTALL ${PKG_NAME}"

  if ! command -v git > /dev/null 2>&1; then
    echo "Lỗi: Cần cài đặt 'git' để tiếp tục." >&2
    return 1
  fi

  local tmp_dir="/tmp/wps-office-19-missing-fonts-on-Linux"
  rm -rf "$tmp_dir"
  mkdir -p "$tmp_dir"

  git clone --depth 1 https://github.com/iykrichie/wps-office-19-missing-fonts-on-Linux.git "$tmp_dir" || {
    echo "Lỗi: Không thể clone repository." >&2
    rm -rf "$tmp_dir"
    return 1
  }

  if [ -d "$tmp_dir" ]; then
    sudo mkdir -p "${TARGET_DIR}"

    # Dùng find để copy an toàn cả .ttf và .TTF mà không bị lỗi khi pattern trống
    sudo find "$tmp_dir" -maxdepth 1 -type f \( -iname "*.ttf" -o -iname "*.otf" \) -exec cp -f {} "${TARGET_DIR}/" \;

    sudo chmod 755 "${TARGET_DIR}"
    sudo chmod 644 "${TARGET_DIR}"/* 2> /dev/null || true
    sudo fc-cache -fv "${FONT_BASE_DIR}"
  else
    echo "Lỗi: Không tìm thấy thư mục $tmp_dir." >&2
    rm -rf "$tmp_dir"
    return 1
  fi

  rm -rf "$tmp_dir"
}

post_remove() {
  echo "--> POST_REMOVE ${PKG_NAME}"
  sudo rm -rf "${TARGET_DIR}"
  sudo fc-cache -fv "${FONT_BASE_DIR}"
}

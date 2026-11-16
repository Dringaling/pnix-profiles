#!/usr/bin/env bash
set -Eeuo pipefail
# ==============================================================================
# PNIX PROFILE HOOKS (base-fonts)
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
#

FONT_BASE_DIR="/usr/local/share/fonts"

install_font() {
  local font_name="$1"
  if [ -z "$font_name" ]; then
    echo "[-] Lỗi: Cần truyền tên font (ví dụ: install_font JetBrainsMono)" >&2
    return 1
  fi
  shift
  local files_to_extract=("$@")
  local target_dir="${FONT_BASE_DIR}/${font_name}"

  if [ -d "$target_dir" ] && [ -n "$(find "$target_dir" -type f \( -name "*.ttf" -o -name "*.otf" \) 2> /dev/null)" ]; then
    echo "[*] Font '${font_name}' đã tồn tại tại ${target_dir}, bỏ qua."
    return 0
  fi

  echo "[+] Đang tải và cài đặt font: ${font_name}..."
  local temp_zip="/tmp/${font_name}.zip"
  local download_url="https://github.com/ryanoasis/nerd-fonts/releases/latest/download/${font_name}.zip"

  sudo mkdir -p "$target_dir"

  if curl -fLo "$temp_zip" "$download_url" || wget -qO "$temp_zip" "$download_url"; then
    if [ ${#files_to_extract[@]} -gt 0 ]; then
      echo "[+] Đang giải nén các biến thể được chỉ định..."
      sudo unzip -qo "$temp_zip" "${files_to_extract[@]}" -d "$target_dir"
    else
      echo "[+] Đang giải nén toàn bộ gói font..."
      sudo unzip -qo "$temp_zip" -d "$target_dir"
    fi

    sudo rm -f "$temp_zip"
    sudo chmod 755 "$target_dir"
    sudo find "$target_dir" -type f -exec chmod 644 {} +

    echo "[✓] Đã cài đặt xong: ${font_name}"
  else
    echo "[-] Tải font '${font_name}' thất bại!" >&2
    sudo rm -rf "$target_dir" "$temp_zip"
    return 1
  fi
}

remove_font() {
  local font_name="$1"
  if [ -z "$font_name" ]; then
    echo "[-] Lỗi: Cần truyền tên font cần gỡ" >&2
    return 1
  fi

  local target_dir="${FONT_BASE_DIR}/${font_name}"
  if [ -d "$target_dir" ]; then
    echo "[-] Đang xóa font: ${font_name}..."
    sudo rm -rf "$target_dir"
    echo "[✓] Đã gỡ bỏ: ${font_name}"
  else
    echo "[*] Font '${font_name}' không tồn tại, bỏ qua."
  fi
}

post_install() {
  echo "--> POST_INSTALL ${PKG_NAME}"

  install_font "JetBrainsMono" \
    "JetBrainsMonoNLNerdFontMono-Regular.ttf" \
    "JetBrainsMonoNLNerdFontMono-Bold.ttf" \
    "JetBrainsMonoNLNerdFontMono-Italic.ttf" \
    "JetBrainsMonoNLNerdFontMono-BoldItalic.ttf"

  fc-cache -fv "${FONT_BASE_DIR}/"
  echo "[✓] Hoàn tất post_install."
}

post_remove() {
  echo "--> POST_REMOVE ${PKG_NAME}"

  remove_font "JetBrainsMono"

  fc-cache -fv "${FONT_BASE_DIR}"
  echo "[✓] Hoàn tất post_install."
}

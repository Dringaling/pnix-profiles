# ==============================================================================
# PNIX PROFILE HOOKS (vietnamese-fonts)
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

post_install() {
  RAW="https://raw.githubusercontent.com/google/fonts/main/ofl"

  # 1. Lexend
  echo "Downloading Lexend..."
  sudo mkdir -p /usr/local/share/fonts/lexend
  sudo curl -sSfL "${RAW}/lexend/Lexend%5Bwght%5D.ttf" \
    -o /usr/local/share/fonts/lexend/Lexend-Variable.ttf

  # 2. Patrick Hand (Regular)
  echo "Downloading Patrick Hand..."
  sudo mkdir -p /usr/local/share/fonts/patrick-hand
  sudo curl -sSfL "${RAW}/patrickhand/PatrickHand-Regular.ttf" \
    -o /usr/local/share/fonts/patrick-hand/PatrickHand-Regular.ttf

  # 3. Be Vietnam Pro
  echo "Downloading Be Vietnam Pro (18 styles)..."
  sudo mkdir -p /usr/local/share/fonts/be-vietnam-pro

  BV_STYLES=(
    "Thin" "ThinItalic"
    "ExtraLight" "ExtraLightItalic"
    "Light" "LightItalic"
    "Regular" "Italic"
    "Medium" "MediumItalic"
    "SemiBold" "SemiBoldItalic"
    "Bold" "BoldItalic"
    "ExtraBold" "ExtraBoldItalic"
    "Black" "BlackItalic"
  )

  for style in "${BV_STYLES[@]}"; do
    sudo curl -sSfL "${RAW}/bevietnampro/BeVietnamPro-${style}.ttf" \
      -o "/usr/local/share/fonts/be-vietnam-pro/BeVietnamPro-${style}.ttf"
  done

  TARGET_DIRS=(
    "/usr/local/share/fonts/lexend"
    "/usr/local/share/fonts/be-vietnam-pro"
    "/usr/local/share/fonts/patrick-hand"
  )

  for dir in "${TARGET_DIRS[@]}"; do
    if [ -d "$dir" ]; then
      sudo chmod 755 "$dir"
      sudo find "$dir" -type f -name "*.ttf" -exec chmod 644 {} +
    fi
  done

  echo "Updating font cache..."
  sudo fc-cache -fv /usr/local/share/fonts

  echo "Done! Verifying installed fonts:"
  fc-list : family | grep -E "Lexend|Be Vietnam Pro|Patrick Hand" | sort -u
}

post_remove() {
  echo "--> POST_REMOVE ${PKG_NAME}"
  sudo rm -rf /usr/local/share/fonts/lexend /usr/local/share/fonts/be-vietnam-pro /usr/local/share/fonts/patrick-hand
  sudo fc-cache -fvv /usr/local/share/fonts
}

# Hooks for the fcitx5-lotus profile (sourced by the backend drivers).
#
# [settings]
# Hooks run as the invoking user after the backend finished. They see NAME,
# PKG_NAME and PKG_VERSION. A non-zero exit aborts the run.
#
# [hooks]

post_install() {
  echo "--> 1. Nạp và cấu hình tự nạp module uinput..."
  sudo modprobe uinput
  echo "uinput" | sudo tee /etc/modules-load.d/uinput.conf > /dev/null
  echo "--> 2. Thiết lập service runit cho user $(whoami)..."
  USER_SV="/etc/sv/fcitx5-lotus.$(whoami)"
  if [ ! -d "$USER_SV" ]; then
    sudo cp -r /usr/share/examples/sv/fcitx5-lotus "$USER_SV"
  fi
  if [ ! -L "/var/service/fcitx5-lotus.$(whoami)" ]; then
    sudo ln -s "$USER_SV" /var/service/
  fi
  echo "--> 3. Kiểm tra và thêm biến môi trường vào ~/.bash_profile..."
  if ! grep -q "GTK_IM_MODULE=fcitx" "${HOME}/.bash_profile" 2> /dev/null; then
    cat << 'EOF' >> "${HOME}/.bash_profile"

# --- Fcitx5 Environment Variables (Managed by pnix) ---
export GTK_IM_MODULE=fcitx
export QT_IM_MODULE=fcitx
export XMODIFIERS=@im=fcitx
export SDL_IM_MODULE=fcitx
export GLFW_IM_MODULE=ibus
EOF

    echo "    Đã cập nhật ~/.bash_profile."
  else
    echo "    Biến môi trường fcitx đã tồn tại, bỏ qua."
  fi
  echo "==> Cấu hình hoàn tất! Đăng xuất hoặc khởi động lại để kích hoạt bộ gõ."
}

post_remove() {
  echo "--> Dọn dẹp service runit..."
  sudo rm -f "/var/service/fcitx5-lotus.$(whoami)"
  sudo rm -rf "/etc/sv/fcitx5-lotus.$(whoami)"
  echo "--> Dọn dẹp khóa RSA của kho VUR..."
  local key_file
  key_file=$(grep -l "osowoso" /var/db/xbps/keys/* 2> /dev/null || true)
  if [ -n "$key_file" ]; then
    sudo rm -f "$key_file"
    echo "    Đã xóa khóa: $key_file"
  fi
}

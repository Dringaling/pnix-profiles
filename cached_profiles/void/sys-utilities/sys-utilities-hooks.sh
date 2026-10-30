# Hooks for the sys-utilities profile (sourced by the backend drivers).
#
# [settings]
# Hooks run as the invoking user after the backend finished. They see NAME,
# PKG_NAME and PKG_VERSION. A non-zero exit aborts the run.
#
# [hooks]

post_install() {
  sudo ln -s /etc/sv/chronyd /var/service/ || true
  sudo ln -sf /usr/share/zoneinfo/Asia/Ho_Chi_Minh /etc/localtime || true
  sudo ln -s /etc/sv/zramen /var/service/ || true
  sudo chronyc makestep || true
  xlocate -S
}

post_remove() {
  echo "--> Dọn dẹp các service runit..."
  if [ -L "/var/service/chronyd" ]; then
    sudo sv stop chronyd 2> /dev/null || true
    sudo rm -f "/var/service/chronyd"
    echo "    Đã dừng và gỡ service chronyd."
  fi
  if [ -L "/var/service/zramen" ]; then
    sudo sv stop zramen 2> /dev/null || true
    sudo rm -f "/var/service/zramen"
    echo "    Đã dừng và gỡ service zramen."
  fi
  if [ -f "/var/cache/xlocate/xlocate.db" ]; then
    sudo rm -f "/var/cache/xlocate/xlocate.db"
    echo "    Đã xóa index cache của xlocate."
  fi
}

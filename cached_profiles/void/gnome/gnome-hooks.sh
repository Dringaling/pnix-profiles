# Hooks for the gnome profile (sourced by the backend drivers).
#
# [settings]
# Hooks run as the invoking user after the backend finished. They see NAME,
# PKG_NAME and PKG_VERSION. A non-zero exit aborts the run.
#
# [hooks]

post_install() {
  sudo ln -s /etc/sv/dbus /var/service/
  sudo ln -s /etc/sv/polkitd /var/service/
}

# Hooks for the aider-requirement profile (sourced by the backend drivers).
#
# [settings]
# Hooks run as the invoking user after the backend finished. They see NAME,
# PKG_NAME and PKG_VERSION. A non-zero exit aborts the run.
#
# [hooks]

post_install() {
  uv tool install --python 3.12 aider-chat
  uv tool update-shell
  source ~/.bashrc
  aider --version
}

post_remove() {
  uv tool uninstall aider-chat
  uv python uninstall 3.12
  rm -f ~/.aider.conf.yml ~/.aider.tags.cache* ~/.aider.chat.history.md
  uv cache clean
}

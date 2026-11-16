# ==============================================================================
# PNIX PROFILE HOOKS (dev-tools)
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
readonly PNPM_MARKER_START="# >>> pnpm configuration >>>"
readonly PNPM_MARKER_END="# <<< pnpm configuration <<<"

readonly CARGO_MARKER_START="# >>> cargo configuration >>>"
readonly CARGO_MARKER_END="# <<< cargo configuration <<<"

post_install() {
  echo "--> POST_INSTALL ${PKG_NAME}"
  uv tool update-shell || true

  git config --global --get-all credential.helper | grep -qx "libsecret" || git config --global --add credential.helper libsecret
  git config --global --get-all credential.helper | grep -qx "oauth" || git config --global --add credential.helper oauth

  export PNPM_HOME="${HOME}/.local/share/pnpm"
  export PATH="${PNPM_HOME}:${PNPM_HOME}/bin:${PATH}"
  mkdir -p "${PNPM_HOME}/bin"

  pnpm i -g bash-language-server
  pnpm i -g pyright
  pnpm i -g vscode-langservers-extracted

  cargo install jinja-lsp
  cargo install cargo-cache
  cargo cache -a

  if ! grep -Fxq "$PNPM_MARKER_START" ~/.bashrc 2> /dev/null; then
    [[ -s ~/.bashrc ]] && [[ -n "$(tail -c1 ~/.bashrc)" ]] && echo "" >> ~/.bashrc

    cat << EOF >> ~/.bashrc
$PNPM_MARKER_START
export PNPM_HOME="\$HOME/.local/share/pnpm"
case ":\$PATH:" in
  *":\$PNPM_HOME:"*|*":\$PNPM_HOME/bin:"*) ;;
  *) export PATH="\$PNPM_HOME:\$PNPM_HOME/bin:\$PATH" ;;
esac
$PNPM_MARKER_END
EOF
  fi

  if ! grep -Fxq "$CARGO_MARKER_START" ~/.bashrc 2> /dev/null; then
    [[ -s ~/.bashrc ]] && [[ -n "$(tail -c1 ~/.bashrc)" ]] && echo "" >> ~/.bashrc

    cat << EOF >> ~/.bashrc
$CARGO_MARKER_START
case ":\$PATH:" in
*":\$HOME/.cargo/bin:"*) ;;
*) export PATH="\$HOME/.cargo/bin:\$PATH" ;;
esac
$CARGO_MARKER_END
EOF
  fi

}

post_remove() {
  echo "--> POST_REMOVE ${PKG_NAME}"

  export PNPM_HOME="${HOME}/.local/share/pnpm"
  export PATH="${PNPM_HOME}:${PNPM_HOME}/bin:${HOME}/.cargo/bin:${PATH}"

  if command -v pnpm > /dev/null 2>&1; then
    pnpm remove -g bash-language-server pyright vscode-langservers-extracted 2> /dev/null || true
    pnpm store prune 2> /dev/null || true
  fi

  if command -v cargo > /dev/null 2>&1; then
    cargo cache -a 2> /dev/null || true
    cargo uninstall jinja-lsp 2> /dev/null || true
    cargo uninstall cargo-cache 2> /dev/null || true
  else
    rm -f "${HOME}/.cargo/bin/jinja-lsp"
    rm -rf "${HOME}/.cargo/registry/cache" \
      "${HOME}/.cargo/registry/src" \
      "${HOME}/.cargo/git"
  fi

  git config --global --unset-all credential.helper "^libsecret$" 2> /dev/null || true
  git config --global --unset-all credential.helper "^oauth$" 2> /dev/null || true

  if [ -f "${HOME}/.bashrc" ]; then
    sed -i '/# uv/{N;d;}' "${HOME}/.bashrc" 2> /dev/null || true
    sed -i "/${PNPM_MARKER_START}/,/${PNPM_MARKER_END}/d" "${HOME}/.bashrc" 2> /dev/null || true
    sed -i "/${CARGO_MARKER_START}/,/${CARGO_MARKER_END}/d" "${HOME}/.bashrc" 2> /dev/null || true
    sed -i -e :a -e '/^\n*$/{$d;N;};/\n$/ba' "${HOME}/.bashrc"
  fi
}

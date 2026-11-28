# shellcheck shell=bash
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

readonly NPM_ALIAS_MARKER_START="# >>> pnpm npm alias >>>"
readonly NPM_ALIAS_MARKER_END="# <<< pnpm npm alias <<<"

declare -ga DEV_TOOLS_GIT_CREDENTIAL_HELPERS=()

# Load global credential.helper values into the module array using NUL separators.
dev_tools_git_credential_load() {
  DEV_TOOLS_GIT_CREDENTIAL_HELPERS=()
  mapfile -d '' -t DEV_TOOLS_GIT_CREDENTIAL_HELPERS < <(git config --global -z --get-all credential.helper 2> /dev/null || true)
}

# Return 0 when the module array contains the value.
dev_tools_git_credential_contains() {
  local needle="$1" value
  for value in "${DEV_TOOLS_GIT_CREDENTIAL_HELPERS[@]}"; do
    [ "$value" = "$needle" ] && return 0
  done
  return 1
}

# Return 0 when no helper value is empty; an empty value resets the list.
dev_tools_git_credential_values_safe() {
  local value
  for value in "${DEV_TOOLS_GIT_CREDENTIAL_HELPERS[@]}"; do
    [ -n "$value" ] || return 1
  done
  return 0
}

# Return 0 when the managed helpers already appear in the desired order.
dev_tools_git_credential_order_correct() {
  local -a desired=() actual=()
  local value index
  for value in libsecret oauth store; do
    if dev_tools_git_credential_contains "$value"; then
      desired+=("$value")
    fi
  done
  for value in "${DEV_TOOLS_GIT_CREDENTIAL_HELPERS[@]}"; do
    case "$value" in
      libsecret | oauth | store) actual+=("$value") ;;
    esac
  done
  [ "${#desired[@]}" -eq "${#actual[@]}" ] || return 1
  for index in "${!desired[@]}"; do
    [ "${desired[index]}" = "${actual[index]}" ] || return 1
  done
  return 0
}

# Rewrite global credential.helper values with the managed helpers in order.
dev_tools_git_credential_reorder() {
  local -a managed_indices=() desired=() new_values=()
  local -A remove_index=()
  local value index desired_index=0
  for value in libsecret oauth store; do
    if dev_tools_git_credential_contains "$value"; then
      desired+=("$value")
    fi
  done
  for index in "${!DEV_TOOLS_GIT_CREDENTIAL_HELPERS[@]}"; do
    case "${DEV_TOOLS_GIT_CREDENTIAL_HELPERS[index]}" in
      libsecret | oauth | store) managed_indices+=("$index") ;;
    esac
  done
  for index in "${managed_indices[@]}"; do
    if [ "$desired_index" -lt "${#desired[@]}" ]; then
      DEV_TOOLS_GIT_CREDENTIAL_HELPERS[index]="${desired[desired_index]}"
      desired_index=$((desired_index + 1))
    else
      remove_index["$index"]=1
    fi
  done
  for index in "${!DEV_TOOLS_GIT_CREDENTIAL_HELPERS[@]}"; do
    [ "${remove_index[$index]:-0}" = "1" ] && continue
    new_values+=("${DEV_TOOLS_GIT_CREDENTIAL_HELPERS[index]}")
  done
  git config --global --unset-all credential.helper 2> /dev/null || true
  for value in "${new_values[@]}"; do
    git config --global --add credential.helper "$value" || return 1
  done
  return 0
}

# Ensure libsecret and oauth exist and keep the managed helpers ordered.
dev_tools_git_credential_configure() {
  local had_libsecret=0 had_oauth=0 had_both=0
  dev_tools_git_credential_load
  if ! dev_tools_git_credential_values_safe; then
    pnix_hook_warn "$(pnix_hook_msg hook.git_credential_order_unsafe \
      "Cannot reorder git credential helpers safely; keeping the current order.")"
    return 0
  fi
  dev_tools_git_credential_contains libsecret && had_libsecret=1
  dev_tools_git_credential_contains oauth && had_oauth=1
  [ "$had_libsecret" -eq 1 ] && [ "$had_oauth" -eq 1 ] && had_both=1

  if [ "$had_libsecret" -eq 0 ]; then
    if git config --global --add credential.helper libsecret; then
      pnix_hook_info "$(pnix_hook_msg hook.git_credential_added \
        "Added git credential helper: %s" libsecret)"
    fi
  fi
  if [ "$had_oauth" -eq 0 ]; then
    if git config --global --add credential.helper oauth; then
      pnix_hook_info "$(pnix_hook_msg hook.git_credential_added \
        "Added git credential helper: %s" oauth)"
    fi
  fi

  dev_tools_git_credential_load
  if dev_tools_git_credential_order_correct; then
    return 0
  fi
  if pnix_hook_assume_no; then
    pnix_hook_info "$(pnix_hook_msg hook.git_credential_order_kept \
      "Keeping the current git credential helper order.")"
    return 0
  fi
  if [ "$had_both" -eq 1 ]; then
    if ! pnix_hook_assume_yes; then
      if ! pnix_hook_interactive; then
        pnix_hook_info "$(pnix_hook_msg hook.git_credential_order_kept \
          "Keeping the current git credential helper order.")"
        return 0
      fi
      if ! pnix_hook_confirm --default yes --prompt "$(pnix_hook_msg \
        hook.git_credential_reorder \
        "Git credential helpers already exist. Reorder them to libsecret -> oauth -> store?")"; then
        pnix_hook_info "$(pnix_hook_msg hook.git_credential_order_kept \
          "Keeping the current git credential helper order.")"
        return 0
      fi
    fi
  else
    if ! pnix_hook_assume_yes && ! pnix_hook_interactive; then
      return 0
    fi
  fi
  if dev_tools_git_credential_reorder; then
    dev_tools_git_credential_load
    if dev_tools_git_credential_order_correct; then
      pnix_hook_info "$(pnix_hook_msg hook.git_credential_reordered \
        "Git credential helper order updated: %s" "${DEV_TOOLS_GIT_CREDENTIAL_HELPERS[*]}")"
      return 0
    fi
  fi
  pnix_hook_warn "$(pnix_hook_msg hook.git_credential_order_unsafe \
    "Cannot reorder git credential helpers safely; keeping the current order.")"
}

# Refresh uv shell integration after installing tools.
dev_tools_update_uv_shell() {
  uv tool update-shell || true
}

# Install the pnpm-based language servers and tools.
dev_tools_install_pnpm_tools() {
  export PNPM_HOME="${HOME}/.local/share/pnpm"
  export PATH="${PNPM_HOME}:${PNPM_HOME}/bin:${PATH}"
  mkdir -p "${PNPM_HOME}/bin"

  pnpm i -g bash-language-server
  pnpm i -g pyright
  pnpm i -g vscode-langservers-extracted
}

# Install the cargo-based tools and prune the cargo cache.
dev_tools_install_cargo_tools() {
  cargo install jinja-lsp
  cargo install cargo-cache
  cargo cache -a
}

# Add the pnpm PATH block to ~/.bashrc once.
dev_tools_write_pnpm_bashrc() {
  if ! grep -Fxq "$PNPM_MARKER_START" "${HOME}/.bashrc" 2> /dev/null; then
    [[ -s "${HOME}/.bashrc" ]] && [[ -n "$(tail -c1 "${HOME}/.bashrc")" ]] && echo "" >> "${HOME}/.bashrc"

    cat << EOF >> "${HOME}/.bashrc"
$PNPM_MARKER_START
export PNPM_HOME="\$HOME/.local/share/pnpm"
case ":\$PATH:" in
  *":\$PNPM_HOME:"*|*":\$PNPM_HOME/bin:"*) ;;
  *) export PATH="\$PNPM_HOME:\$PNPM_HOME/bin:\$PATH" ;;
esac
$PNPM_MARKER_END
EOF
  fi
}

# Add the cargo PATH block to ~/.bashrc once.
dev_tools_write_cargo_bashrc() {
  if ! grep -Fxq "$CARGO_MARKER_START" "${HOME}/.bashrc" 2> /dev/null; then
    [[ -s "${HOME}/.bashrc" ]] && [[ -n "$(tail -c1 "${HOME}/.bashrc")" ]] && echo "" >> "${HOME}/.bashrc"

    cat << EOF >> "${HOME}/.bashrc"
$CARGO_MARKER_START
case ":\$PATH:" in
*":\$HOME/.cargo/bin:"*) ;;
*) export PATH="\$HOME/.cargo/bin:\$PATH" ;;
esac
$CARGO_MARKER_END
EOF
  fi
}

# Add the npm -> pnpm alias to existing ~/.bashrc and ~/.zshrc files.
dev_tools_write_npm_alias_blocks() {
  local rc
  for rc in "${HOME}/.bashrc" "${HOME}/.zshrc"; do
    [ -f "$rc" ] || continue
    if grep -Fxq "$NPM_ALIAS_MARKER_START" "$rc" 2> /dev/null; then
      continue
    fi
    if grep -Eq '^[[:space:]]*alias[[:space:]]+npm=' "$rc" 2> /dev/null; then
      pnix_hook_warn "$(pnix_hook_msg hook.npm_alias_overrides_existing \
        "Existing npm alias in %s will be overridden by pnpm." "$rc")"
    fi
    if [ -s "$rc" ] && [ -n "$(tail -c1 "$rc")" ]; then
      echo "" >> "$rc"
    fi
    cat << EOF >> "$rc"
$NPM_ALIAS_MARKER_START
alias npm='pnpm'
$NPM_ALIAS_MARKER_END
EOF
  done
}

# Remove the pnpm tools and prune the pnpm store.
dev_tools_remove_pnpm_tools() {
  export PNPM_HOME="${HOME}/.local/share/pnpm"
  export PATH="${PNPM_HOME}:${PNPM_HOME}/bin:${HOME}/.cargo/bin:${PATH}"

  if command -v pnpm > /dev/null 2>&1; then
    pnpm remove -g bash-language-server pyright vscode-langservers-extracted 2> /dev/null || true
    pnpm store prune 2> /dev/null || true
  fi
}

# Remove the cargo tools and prune cargo caches.
dev_tools_remove_cargo_tools() {
  export PATH="${HOME}/.cargo/bin:${PATH}"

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
}

# Remove the managed git credential helpers.
dev_tools_git_credential_remove() {
  git config --global --unset-all credential.helper "^libsecret$" 2> /dev/null || true
  git config --global --unset-all credential.helper "^oauth$" 2> /dev/null || true
}

# Remove the pnpm/cargo blocks and uv shell line from ~/.bashrc.
dev_tools_remove_bashrc_blocks() {
  if [ -f "${HOME}/.bashrc" ]; then
    sed -i '/# uv/{N;d;}' "${HOME}/.bashrc" 2> /dev/null || true
    sed -i "/${PNPM_MARKER_START}/,/${PNPM_MARKER_END}/d" "${HOME}/.bashrc" 2> /dev/null || true
    sed -i "/${CARGO_MARKER_START}/,/${CARGO_MARKER_END}/d" "${HOME}/.bashrc" 2> /dev/null || true
    sed -i -e :a -e '/^\n*$/{$d;N;};/\n$/ba' "${HOME}/.bashrc"
  fi
}

# Remove the npm -> pnpm alias block from existing rc files.
dev_tools_remove_npm_alias_blocks() {
  local rc
  for rc in "${HOME}/.bashrc" "${HOME}/.zshrc"; do
    [ -f "$rc" ] || continue
    sed -i "/${NPM_ALIAS_MARKER_START}/,/${NPM_ALIAS_MARKER_END}/d" "$rc" 2> /dev/null || true
  done
}

post_install() {
  echo "--> POST_INSTALL ${PKG_NAME}"
  dev_tools_update_uv_shell
  dev_tools_git_credential_configure
  dev_tools_install_pnpm_tools
  dev_tools_install_cargo_tools
  dev_tools_write_pnpm_bashrc
  dev_tools_write_cargo_bashrc
  dev_tools_write_npm_alias_blocks
}

post_upgrade() {
  echo "--> POST_UPGRADE ${PKG_NAME}"
  dev_tools_update_uv_shell
  dev_tools_git_credential_configure
  dev_tools_install_pnpm_tools
  dev_tools_install_cargo_tools
  dev_tools_write_pnpm_bashrc
  dev_tools_write_cargo_bashrc
  dev_tools_write_npm_alias_blocks
}

post_remove() {
  echo "--> POST_REMOVE ${PKG_NAME}"
  dev_tools_remove_pnpm_tools
  dev_tools_remove_cargo_tools
  dev_tools_git_credential_remove
  dev_tools_remove_bashrc_blocks
  dev_tools_remove_npm_alias_blocks
}

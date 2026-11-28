# shellcheck shell=bash
# ==============================================================================
# PNIX PROFILE HOOKS (wps-office-src)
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
#   post_install() and post_upgrade() apply five fixes:
#   1. Pin libfreetype next to the WPS binaries (font rendering).
#   2. Install the missing WPS 19 fonts.
#   3. Write the standard MIME override.
#   4. Install per-app desktop entries with fcitx/xcb environment.
#   5. Offer to disable the WPS cloud service.
#   post_remove() cleans pnix-owned files, restores backups, removes WPS's
#   Override.xml, and restores the cloud service execute bit.
#
#   post_install() và post_upgrade() áp dụng năm fix:
#   1. Ghim libfreetype cạnh binary WPS (render font).
#   2. Cài font WPS 19 còn thiếu.
#   3. Ghi MIME override chuẩn.
#   4. Cài desktop entry riêng cho từng app, kèm môi trường fcitx/xcb.
#   5. Hỏi có tắt cloud service của WPS không.
#   post_remove() dọn file do pnix tạo, khôi phục backup, xóa Override.xml của
#   WPS, và trả lại quyền thực thi cho cloud service.
# ==============================================================================

WPS_OFFICE_DIR="/opt/kingsoft/wps-office/office6"
WPS_FREETYPE="${WPS_OFFICE_DIR}/libfreetype.so.6"
WPS_FREETYPE_BAK="${WPS_FREETYPE}.pnix-bak"

# libfreetype 2.13.0-1 (x86_64) from the Arch Linux archive; WPS ships an old
# build that renders fonts incorrectly on current systems.
WPS_FREETYPE_URL="https://archive.archlinux.org/packages/f/freetype2/freetype2-2.13.0-1-x86_64.pkg.tar.zst"
WPS_FREETYPE_MEMBER="usr/lib/libfreetype.so.6.19.0"
WPS_FREETYPE_SHA256="ef8dc335c1a27f4a92c27d73392b8a219a77fcbf145de8d62bbf828d232c4f18"

# Missing WPS 19 fonts (TrueType/OpenType files) and their target directory.
WPS_FONT_BASE_DIR="/usr/local/share/fonts"
WPS_FONT_DIR="${WPS_FONT_BASE_DIR}/wps-19-missing"
WPS_FONTS_REPO="https://github.com/iykrichie/wps-office-19-missing-fonts-on-Linux.git"

# MIME override: WPS writes Override.xml claiming the Office extensions as
# application/wps-office.* at weight 100. Redeclaring the standard types at the
# same weight makes shared-mime-info prefer them (equal weights sort by type
# name, and application/vnd.*/application/msword/application/rtf come first).
WPS_MIME_BASE="${XDG_DATA_HOME:-${HOME:-}/.local/share}/mime"
WPS_MIME_PKG_DIR="${WPS_MIME_BASE}/packages"
WPS_MIME_FILE="${WPS_MIME_PKG_DIR}/override-wps.xml"
WPS_MIME_BAK="${WPS_MIME_FILE}.pnix-bak"
WPS_MIME_WPS_OVERRIDE="${WPS_MIME_PKG_DIR}/Override.xml"
WPS_MIME_MARKER="managed by pnix profile wps-office-src"

# Per-app desktop entries. Overriding them in the user directory keeps the
# package files untouched and survives WPS updates.
WPS_DESKTOP_SYSTEM_DIR="${WPS_DESKTOP_SYSTEM_DIR:-/usr/share/applications}"
WPS_DESKTOP_USER_DIR="${XDG_DATA_HOME:-${HOME:-}/.local/share}/applications"
WPS_DESKTOP_MARKER="# managed by pnix profile wps-office-src"
WPS_DESKTOP_APPS="wps et wpp pdf"

# Cloud service: WPS spawns wpscloudsvr from the install directory. Removing
# the execute bit stops it; the marker records that pnix made the change.
WPS_CLOUD_SVR="${WPS_OFFICE_DIR}/wpscloudsvr"
WPS_CLOUD_MARKER="${XDG_STATE_HOME:-${HOME:-}/.local/state}/pnix/wps-office-src/cloud-disabled"

# Run a command as root: elevate when the pnix drivers provide it, sudo otherwise.
wps_as_root() {
  if command -v elevate > /dev/null 2>&1; then
    elevate "$@"
  else
    sudo "$@"
  fi
}

# True when <file> is the libfreetype build this profile expects.
wps_freetype_is_fixed() {
  local file="${1:-}"
  [ -f "$file" ] || return 1
  [ "$(sha256sum "$file" | awk '{print $1}')" = "$WPS_FREETYPE_SHA256" ]
}

# Drop leftovers of the manual fix documented in the profile.
wps_clean_leftovers() {
  local tmp="${TMPDIR:-/tmp}"
  rm -f "$tmp"/libfreetype-*.pkg.tar.zst "$tmp"/freetype2-*.pkg.tar.zst 2> /dev/null || true
  rm -f "$tmp"/usr/lib/libfreetype.so "$tmp"/usr/lib/libfreetype.so.6* 2> /dev/null || true
  rmdir "$tmp/usr/lib" "$tmp/usr" 2> /dev/null || true
  rm -rf "$tmp/wps-office-19-missing-fonts-on-Linux" 2> /dev/null || true
  if [ -n "${HOME:-}" ] && [ -d "${HOME}/.local/lib/wps-compat" ]; then
    rm -rf "${HOME}/.local/lib/wps-compat"
    pnix_hook_info "$(pnix_hook_msg hook.cleanup.wps_compat \
      'Removed %s (LD_PRELOAD workaround).' "${HOME}/.local/lib/wps-compat")"
  fi
}

# Fetch libfreetype into <dir> and print the extracted library path.
wps_fetch_freetype() {
  local dir="$1" pkg="$1/freetype2.pkg.tar.zst"
  if ! curl -fsSL -o "$pkg" "$WPS_FREETYPE_URL"; then
    pnix_hook_err "$(pnix_hook_msg hook.freetype.download_failed \
      'Cannot download %s.' "$WPS_FREETYPE_URL")"
    return 1
  fi
  if ! tar -I zstd -xf "$pkg" -C "$dir" "$WPS_FREETYPE_MEMBER"; then
    pnix_hook_err "$(pnix_hook_msg hook.freetype.member_missing \
      '%s is missing from the downloaded package.' "$WPS_FREETYPE_MEMBER")"
    return 1
  fi
  printf '%s\n' "${dir}/${WPS_FREETYPE_MEMBER}"
}

# Pin libfreetype next to the WPS binaries (see the header comment).
wps_apply_freetype() {
  local src="${WPS_FREETYPE_SRC:-}" tmpdir=""

  if [ ! -d "$WPS_OFFICE_DIR" ]; then
    pnix_hook_warn "$(pnix_hook_msg hook.freetype.no_dir \
      '%s not found; is wps-office installed? Skipping the libfreetype fix.' "$WPS_OFFICE_DIR")"
    return 0
  fi

  if wps_freetype_is_fixed "$WPS_FREETYPE"; then
    pnix_hook_info "$(pnix_hook_msg hook.freetype.pinned \
      'libfreetype already pinned; nothing to do.')"
    return 0
  fi

  if [ -z "$src" ]; then
    if ! command -v curl > /dev/null 2>&1 || ! command -v zstd > /dev/null 2>&1; then
      pnix_hook_err "$(pnix_hook_msg hook.freetype.need_tools \
        'curl and zstd are required to fetch libfreetype.')"
      return 1
    fi
    tmpdir="$(mktemp -d "${TMPDIR:-/tmp}/pnix-wps-freetype-XXXXXX")" || return 1
    if ! src="$(wps_fetch_freetype "$tmpdir")"; then
      rm -rf "$tmpdir"
      return 1
    fi
  fi

  if ! wps_freetype_is_fixed "$src"; then
    pnix_hook_err "$(pnix_hook_msg hook.freetype.bad_sha \
      'Unexpected SHA256 for %s; refusing to install it.' "$src")"
    [ -n "$tmpdir" ] && rm -rf "$tmpdir"
    return 1
  fi

  # The package ships no libfreetype, so normally there is nothing to back up;
  # keep a foreign file (if any) so post_remove() can put it back.
  if [ -e "$WPS_FREETYPE" ] && [ ! -e "$WPS_FREETYPE_BAK" ]; then
    if ! wps_as_root cp -a "$WPS_FREETYPE" "$WPS_FREETYPE_BAK"; then
      pnix_hook_err "$(pnix_hook_msg hook.file.backup_failed \
        'Cannot back up %s.' "$WPS_FREETYPE")"
      [ -n "$tmpdir" ] && rm -rf "$tmpdir"
      return 1
    fi
  fi

  if ! wps_as_root cp -Lf "$src" "$WPS_FREETYPE" || ! wps_as_root chmod 644 "$WPS_FREETYPE"; then
    pnix_hook_err "$(pnix_hook_msg hook.freetype.install_failed \
      'Cannot install %s into %s.' "$src" "$WPS_FREETYPE")"
    [ -n "$tmpdir" ] && rm -rf "$tmpdir"
    return 1
  fi

  [ -n "$tmpdir" ] && rm -rf "$tmpdir"
  pnix_hook_ok "$(pnix_hook_msg hook.freetype.installed \
    'Installed libfreetype 2.13.0 (libfreetype.so.6.19.0) into %s.' "$WPS_FREETYPE")"
}

# Install the missing WPS 19 fonts and refresh the font cache.
wps_apply_fonts() {
  local tmpdir="${TMPDIR:-/tmp}/wps-office-19-missing-fonts-on-Linux"
  local -a fonts=()

  if ! command -v git > /dev/null 2>&1; then
    pnix_hook_err "$(pnix_hook_msg hook.fonts.need_git \
      'git is required to fetch the missing WPS fonts.')"
    return 1
  fi
  if ! command -v fc-cache > /dev/null 2>&1; then
    pnix_hook_err "$(pnix_hook_msg hook.fonts.need_fc_cache \
      'fc-cache not found; install fontconfig to register the fonts.')"
    return 1
  fi

  rm -rf "$tmpdir"
  if ! git clone --depth 1 "$WPS_FONTS_REPO" "$tmpdir"; then
    rm -rf "$tmpdir"
    pnix_hook_err "$(pnix_hook_msg hook.fonts.clone_failed \
      'Cannot clone %s.' "$WPS_FONTS_REPO")"
    return 1
  fi

  mapfile -t fonts < <(find "$tmpdir" -maxdepth 1 -type f \( -iname "*.ttf" -o -iname "*.otf" \))
  if [ "${#fonts[@]}" -eq 0 ]; then
    rm -rf "$tmpdir"
    pnix_hook_err "$(pnix_hook_msg hook.fonts.none \
      'No .ttf/.otf font files found in %s.' "$WPS_FONTS_REPO")"
    return 1
  fi

  if ! wps_as_root mkdir -p "$WPS_FONT_DIR" || ! wps_as_root cp -f "${fonts[@]}" "${WPS_FONT_DIR}/"; then
    rm -rf "$tmpdir"
    pnix_hook_err "$(pnix_hook_msg hook.fonts.install_failed \
      'Cannot install the fonts into %s.' "$WPS_FONT_DIR")"
    return 1
  fi
  rm -rf "$tmpdir"

  wps_as_root chmod 755 "$WPS_FONT_DIR" || true
  wps_as_root chmod 644 "${WPS_FONT_DIR}"/* 2> /dev/null || true
  if ! wps_as_root fc-cache -f "$WPS_FONT_BASE_DIR"; then
    pnix_hook_warn "$(pnix_hook_msg hook.fonts.fc_cache_failed \
      'fc-cache failed; run it manually: fc-cache -f %s' "$WPS_FONT_BASE_DIR")"
  fi
  pnix_hook_ok "$(pnix_hook_msg hook.fonts.installed \
    'Installed %s missing font(s) into %s.' "${#fonts[@]}" "$WPS_FONT_DIR")"
}

# Ask before replacing a file pnix does not own. Enter/non-interactive = no
# (the safe default: keep a backup). This deliberately ignores -y so a global
# assume-yes never overwrites a user file without a backup.
wps_confirm() {
  local prompt="$1" answer=""
  if [ "${PNIX_NO_PROMPT:-0}" = "1" ]; then
    return 1
  fi
  if [ "${PNIX_ASSUME_TTY:-0}" != "1" ] && [ ! -t 0 ]; then
    return 1
  fi
  printf '%s [y/N] ' "$prompt"
  read -r answer || answer=""
  case "$answer" in
    [yY]*) return 0 ;;
    *) return 1 ;;
  esac
}

# Move <file> to <bak>, avoiding overwriting an existing backup.
wps_backup_file() {
  local file="$1" bak="$2" alt
  if [ -e "$bak" ]; then
    alt="${bak}.$(date +%s)"
    pnix_hook_warn "$(pnix_hook_msg hook.file.backup_exists \
      'Backup %s already exists; using %s.' "$bak" "$alt")"
    bak="$alt"
  fi
  mv -f "$file" "$bak"
}

# Print the shared-mime-info override: standard types at the same weight WPS
# uses (100), so they win the equal-weight sort.
wps_mime_xml() {
  cat << 'EOF'
<?xml version="1.0" encoding="utf-8"?>
<!-- managed by pnix profile wps-office-src; do not edit -->
<mime-info xmlns="http://www.freedesktop.org/standards/shared-mime-info">
  <!-- Word -->
  <mime-type type="application/msword">
    <glob pattern="*.doc" weight="100"/>
  </mime-type>
  <mime-type type="application/vnd.ms-word.document.macroEnabled.12">
    <glob pattern="*.docm" weight="100"/>
  </mime-type>
  <mime-type type="application/msword-template">
    <glob pattern="*.dot" weight="100"/>
  </mime-type>
  <mime-type type="application/vnd.ms-word.template.macroEnabled.12">
    <glob pattern="*.dotm" weight="100"/>
  </mime-type>
  <mime-type type="application/vnd.openxmlformats-officedocument.wordprocessingml.template">
    <glob pattern="*.dotx" weight="100"/>
  </mime-type>
  <mime-type type="application/vnd.openxmlformats-officedocument.wordprocessingml.document">
    <glob pattern="*.docx" weight="100"/>
  </mime-type>
  <mime-type type="application/rtf">
    <glob pattern="*.rtf" weight="100"/>
  </mime-type>
  <!-- Excel -->
  <mime-type type="application/vnd.ms-excel">
    <glob pattern="*.xls" weight="100"/>
    <glob pattern="*.xlt" weight="100"/>
  </mime-type>
  <mime-type type="application/vnd.ms-excel.sheet.macroEnabled.12">
    <glob pattern="*.xlsm" weight="100"/>
  </mime-type>
  <mime-type type="application/vnd.ms-excel.template.macroEnabled.12">
    <glob pattern="*.xltm" weight="100"/>
  </mime-type>
  <mime-type type="application/vnd.openxmlformats-officedocument.spreadsheetml.template">
    <glob pattern="*.xltx" weight="100"/>
  </mime-type>
  <mime-type type="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet">
    <glob pattern="*.xlsx" weight="100"/>
  </mime-type>
  <!-- PowerPoint -->
  <mime-type type="application/vnd.ms-powerpoint">
    <glob pattern="*.ppt" weight="100"/>
    <glob pattern="*.pps" weight="100"/>
    <glob pattern="*.pot" weight="100"/>
  </mime-type>
  <mime-type type="application/vnd.ms-powerpoint.presentation.macroEnabled.12">
    <glob pattern="*.pptm" weight="100"/>
  </mime-type>
  <mime-type type="application/vnd.ms-powerpoint.template.macroEnabled.12">
    <glob pattern="*.potm" weight="100"/>
  </mime-type>
  <mime-type type="application/vnd.openxmlformats-officedocument.presentationml.template">
    <glob pattern="*.potx" weight="100"/>
  </mime-type>
  <mime-type type="application/vnd.openxmlformats-officedocument.presentationml.presentation">
    <glob pattern="*.pptx" weight="100"/>
  </mime-type>
  <mime-type type="application/vnd.openxmlformats-officedocument.presentationml.slideshow">
    <glob pattern="*.ppsx" weight="100"/>
  </mime-type>
</mime-info>
EOF
}

# True when the installed override already has the expected content.
wps_mime_content_matches() {
  [ -f "$WPS_MIME_FILE" ] || return 1
  cmp -s <(wps_mime_xml) "$WPS_MIME_FILE"
}

# Rebuild the user MIME cache after changing override-wps.xml.
wps_mime_refresh() {
  if ! command -v update-mime-database > /dev/null 2>&1; then
    pnix_hook_err "$(pnix_hook_msg hook.mime.need_tool \
      'update-mime-database not found; install shared-mime-info.')"
    return 1
  fi
  if ! update-mime-database "$WPS_MIME_BASE"; then
    pnix_hook_err "$(pnix_hook_msg hook.mime.refresh_failed \
      'update-mime-database failed for %s.' "$WPS_MIME_BASE")"
    return 1
  fi
  return 0
}

# Install the standard MIME override next to WPS's Override.xml.
wps_mime_install() {
  if [ -z "${XDG_DATA_HOME:-}" ] && [ -z "${HOME:-}" ]; then
    pnix_hook_err "$(pnix_hook_msg hook.mime.no_home \
      'Neither XDG_DATA_HOME nor HOME is set; cannot install the MIME override.')"
    return 1
  fi

  if ! mkdir -p "$WPS_MIME_PKG_DIR"; then
    pnix_hook_err "$(pnix_hook_msg hook.file.mkdir_failed \
      'Cannot create %s.' "$WPS_MIME_PKG_DIR")"
    return 1
  fi

  if [ -L "$WPS_MIME_FILE" ]; then
    pnix_hook_warn "$(pnix_hook_msg hook.file.symlink_skipped \
      '%s is a symlink; skipping.' "$WPS_MIME_FILE")"
    return 1
  fi

  if [ -e "$WPS_MIME_FILE" ] && ! grep -qF "$WPS_MIME_MARKER" "$WPS_MIME_FILE"; then
    pnix_hook_warn "$(pnix_hook_msg hook.file.foreign \
      '%s exists and is not managed by pnix:' "$WPS_MIME_FILE")"
    sed 's/^/    /' "$WPS_MIME_FILE"
    if wps_confirm "$(pnix_hook_msg hook.file.overwrite_prompt \
      'Overwrite it without a backup?')"; then
      rm -f "$WPS_MIME_BAK"
      pnix_hook_info "$(pnix_hook_msg hook.file.overwrite \
        'Overwriting %s without a backup.' "$WPS_MIME_FILE")"
    elif ! wps_backup_file "$WPS_MIME_FILE" "$WPS_MIME_BAK"; then
      pnix_hook_err "$(pnix_hook_msg hook.file.backup_failed \
        'Cannot back up %s.' "$WPS_MIME_FILE")"
      return 1
    else
      pnix_hook_info "$(pnix_hook_msg hook.file.backed_up \
        'Backed up the existing file to %s.' "$WPS_MIME_BAK")"
    fi
  fi

  if wps_mime_content_matches; then
    pnix_hook_info "$(pnix_hook_msg hook.file.up_to_date \
      '%s already up to date.' "$WPS_MIME_FILE")"
  else
    if ! wps_mime_xml > "$WPS_MIME_FILE"; then
      pnix_hook_err "$(pnix_hook_msg hook.file.write_failed \
        'Cannot write %s.' "$WPS_MIME_FILE")"
      return 1
    fi
    chmod 644 "$WPS_MIME_FILE" 2> /dev/null || true
    pnix_hook_ok "$(pnix_hook_msg hook.file.written \
      'Wrote %s.' "$WPS_MIME_FILE")"
  fi

  wps_mime_refresh || return 1
}

# Remove the MIME override, restoring a foreign file saved by the install.
wps_mime_remove() {
  local rc=0

  if [ -e "$WPS_MIME_BAK" ]; then
    if [ -e "$WPS_MIME_FILE" ] && ! grep -qF "$WPS_MIME_MARKER" "$WPS_MIME_FILE"; then
      pnix_hook_warn "$(pnix_hook_msg hook.file.restore_skipped \
        'Not restoring %s: the current file is not managed by pnix.' "$WPS_MIME_FILE")"
    elif ! mv -f "$WPS_MIME_BAK" "$WPS_MIME_FILE"; then
      pnix_hook_err "$(pnix_hook_msg hook.file.restore_failed \
        'Cannot restore %s from %s.' "$WPS_MIME_FILE" "$WPS_MIME_BAK")"
      rc=1
    else
      pnix_hook_info "$(pnix_hook_msg hook.file.restored \
        'Restored the previous %s.' "$WPS_MIME_FILE")"
    fi
  elif [ -e "$WPS_MIME_FILE" ] && grep -qF "$WPS_MIME_MARKER" "$WPS_MIME_FILE"; then
    if ! rm -f "$WPS_MIME_FILE"; then
      pnix_hook_err "$(pnix_hook_msg hook.file.remove_failed \
        'Cannot remove %s.' "$WPS_MIME_FILE")"
      rc=1
    else
      pnix_hook_info "$(pnix_hook_msg hook.file.removed \
        'Removed %s.' "$WPS_MIME_FILE")"
    fi
  fi

  if [ -e "$WPS_MIME_WPS_OVERRIDE" ]; then
    if grep -qF 'application/wps-office' "$WPS_MIME_WPS_OVERRIDE"; then
      if ! rm -f "$WPS_MIME_WPS_OVERRIDE"; then
        pnix_hook_err "$(pnix_hook_msg hook.file.remove_failed \
          'Cannot remove %s.' "$WPS_MIME_WPS_OVERRIDE")"
        rc=1
      else
        pnix_hook_info "$(pnix_hook_msg hook.mime.wps_removed \
          "Removed WPS's %s." "$WPS_MIME_WPS_OVERRIDE")"
      fi
    else
      pnix_hook_warn "$(pnix_hook_msg hook.mime.wps_kept \
        '%s is not the WPS override; leaving it alone.' "$WPS_MIME_WPS_OVERRIDE")"
    fi
  fi

  if [ -d "$WPS_MIME_BASE" ]; then
    wps_mime_refresh || rc=1
  fi
  return "$rc"
}

# True when fcitx5 is running and reachable over the user D-Bus session.
wps_fcitx_available() {
  case "${XMODIFIERS:-}${QT_IM_MODULE:-}${GTK_IM_MODULE:-}" in
    *ibus*) return 1 ;;
  esac
  command -v fcitx5-remote > /dev/null 2>&1 || return 1
  [ -n "${DBUS_SESSION_BUS_ADDRESS:-}" ] || return 1
  fcitx5-remote --check > /dev/null 2>&1
}

# Print the environment assignments for the desktop Exec line.
wps_desktop_env_vars() {
  local vars="QT_QPA_PLATFORM=xcb"
  if wps_fcitx_available; then
    vars="XMODIFIERS=@im=fcitx QT_IM_MODULE=fcitx GTK_IM_MODULE=fcitx $vars"
  fi
  printf '%s' "$vars"
}

# Print the standard MIME types each WPS app should advertise.
wps_desktop_mime_types() {
  case "$1" in
    wps)
      printf '%s' "application/msword;application/msword-template;application/rtf;application/vnd.ms-word.document.macroEnabled.12;application/vnd.ms-word.template.macroEnabled.12;application/vnd.openxmlformats-officedocument.wordprocessingml.document;application/vnd.openxmlformats-officedocument.wordprocessingml.template"
      ;;
    et)
      printf '%s' "application/vnd.ms-excel;application/vnd.ms-excel.sheet.macroEnabled.12;application/vnd.ms-excel.template.macroEnabled.12;application/vnd.openxmlformats-officedocument.spreadsheetml.sheet;application/vnd.openxmlformats-officedocument.spreadsheetml.template"
      ;;
    wpp)
      printf '%s' "application/vnd.ms-powerpoint;application/vnd.ms-powerpoint.presentation.macroEnabled.12;application/vnd.ms-powerpoint.template.macroEnabled.12;application/vnd.openxmlformats-officedocument.presentationml.presentation;application/vnd.openxmlformats-officedocument.presentationml.slideshow;application/vnd.openxmlformats-officedocument.presentationml.template"
      ;;
    pdf)
      printf '%s' "application/pdf"
      ;;
  esac
}

# Source and target paths for one app's desktop entry.
wps_desktop_source() {
  printf '%s/wps-office-%s.desktop\n' "$WPS_DESKTOP_SYSTEM_DIR" "$1"
}

wps_desktop_target() {
  printf '%s/wps-office-%s.desktop\n' "$WPS_DESKTOP_USER_DIR" "$1"
}

# Render one desktop entry with the env prefix and standard MIME types.
wps_desktop_render() {
  local app="$1" source exec_line mime_line type seen_mime=0
  local vars
  local -a existing=() required=()
  local -A seen=()

  source="$(wps_desktop_source "$app")"
  vars="$(wps_desktop_env_vars)"

  printf '%s\n' "$WPS_DESKTOP_MARKER"
  while IFS= read -r line || [ -n "$line" ]; do
    case "$line" in
      Exec=*)
        exec_line="${line#Exec=}"
        if [ "${exec_line#env }" != "$exec_line" ]; then
          exec_line="env ${vars} ${exec_line#env }"
        else
          exec_line="env ${vars} ${exec_line}"
        fi
        printf 'Exec=%s\n' "$exec_line"
        ;;
      MimeType=*)
        seen_mime=1
        mime_line="${line#MimeType=}"
        mapfile -t existing < <(printf '%s\n' "$mime_line" | tr ';' '\n')
        for type in "${existing[@]}"; do
          [ -n "$type" ] && seen["$type"]=1
        done
        mapfile -t required < <(wps_desktop_mime_types "$app" | tr ';' '\n')
        for type in "${required[@]}"; do
          [ -n "$type" ] || continue
          if [ -z "${seen[$type]:-}" ]; then
            mime_line="${mime_line%;};${type};"
            seen["$type"]=1
          fi
        done
        case "$mime_line" in
          *\;) ;;
          *) mime_line="${mime_line};" ;;
        esac
        printf 'MimeType=%s\n' "$mime_line"
        ;;
      *)
        printf '%s\n' "$line"
        ;;
    esac
  done < "$source"

  if [ "$seen_mime" -eq 0 ]; then
    printf 'MimeType=%s;\n' "$(wps_desktop_mime_types "$app")"
  fi
}

# Install one desktop entry, backing up a foreign file first.
wps_desktop_install() {
  local app="$1" source target bak rendered
  source="$(wps_desktop_source "$app")"
  target="$(wps_desktop_target "$app")"
  bak="${target}.pnix-bak"

  if [ ! -f "$source" ]; then
    pnix_hook_warn "$(pnix_hook_msg hook.file.source_missing \
      '%s not found; skipping.' "$source")"
    return 0
  fi

  if ! mkdir -p "$WPS_DESKTOP_USER_DIR"; then
    pnix_hook_err "$(pnix_hook_msg hook.file.mkdir_failed \
      'Cannot create %s.' "$WPS_DESKTOP_USER_DIR")"
    return 1
  fi

  if [ -L "$target" ]; then
    pnix_hook_warn "$(pnix_hook_msg hook.file.symlink_skipped \
      '%s is a symlink; skipping.' "$target")"
    return 1
  fi

  if [ -e "$target" ] && ! grep -qF "$WPS_DESKTOP_MARKER" "$target"; then
    pnix_hook_warn "$(pnix_hook_msg hook.file.foreign \
      '%s exists and is not managed by pnix:' "$target")"
    sed 's/^/    /' "$target"
    if wps_confirm "$(pnix_hook_msg hook.file.overwrite_prompt \
      'Overwrite it without a backup?')"; then
      rm -f "$bak"
      pnix_hook_info "$(pnix_hook_msg hook.file.overwrite \
        'Overwriting %s without a backup.' "$target")"
    elif ! wps_backup_file "$target" "$bak"; then
      pnix_hook_err "$(pnix_hook_msg hook.file.backup_failed \
        'Cannot back up %s.' "$target")"
      return 1
    else
      pnix_hook_info "$(pnix_hook_msg hook.file.backed_up \
        'Backed up the existing file to %s.' "$bak")"
    fi
  fi

  rendered="$(wps_desktop_render "$app")" || return 1
  if [ -f "$target" ] && printf '%s\n' "$rendered" | cmp -s - "$target"; then
    pnix_hook_info "$(pnix_hook_msg hook.file.up_to_date \
      '%s already up to date.' "$target")"
    return 0
  fi
  if ! printf '%s\n' "$rendered" > "$target"; then
    pnix_hook_err "$(pnix_hook_msg hook.file.write_failed \
      'Cannot write %s.' "$target")"
    return 1
  fi
  chmod 644 "$target" 2> /dev/null || true
  pnix_hook_ok "$(pnix_hook_msg hook.file.installed \
    'Installed %s.' "$target")"
}

# Remove one desktop entry, restoring a foreign file saved by the install.
wps_desktop_remove() {
  local app="$1" target bak
  target="$(wps_desktop_target "$app")"
  bak="${target}.pnix-bak"

  if [ -e "$bak" ]; then
    if [ -e "$target" ] && ! grep -qF "$WPS_DESKTOP_MARKER" "$target"; then
      pnix_hook_warn "$(pnix_hook_msg hook.file.restore_skipped \
        'Not restoring %s: the current file is not managed by pnix.' "$target")"
      return 0
    fi
    if ! mv -f "$bak" "$target"; then
      pnix_hook_err "$(pnix_hook_msg hook.file.restore_failed \
        'Cannot restore %s from %s.' "$target" "$bak")"
      return 1
    fi
    pnix_hook_info "$(pnix_hook_msg hook.file.restored \
      'Restored the previous %s.' "$target")"
    return 0
  fi

  if [ -e "$target" ] && grep -qF "$WPS_DESKTOP_MARKER" "$target"; then
    if ! rm -f "$target"; then
      pnix_hook_err "$(pnix_hook_msg hook.file.remove_failed \
        'Cannot remove %s.' "$target")"
      return 1
    fi
    pnix_hook_info "$(pnix_hook_msg hook.file.removed \
      'Removed %s.' "$target")"
  fi
  return 0
}

# Refresh desktop caches when the desktop environment provides the tools.
wps_desktop_refresh() {
  local cmd
  if command -v update-desktop-database > /dev/null 2>&1; then
    if ! update-desktop-database "$WPS_DESKTOP_USER_DIR"; then
      pnix_hook_warn "$(pnix_hook_msg hook.desktop.refresh_failed \
        'Cannot refresh the desktop database for %s.' "$WPS_DESKTOP_USER_DIR")"
    fi
  else
    pnix_hook_warn "$(pnix_hook_msg hook.desktop.need_tool \
      'update-desktop-database not found; install desktop-file-utils.')"
  fi
  for cmd in kbuildsycoca6 kbuildsycoca5; do
    if command -v "$cmd" > /dev/null 2>&1; then
      "$cmd" --noincremental > /dev/null 2>&1 || pnix_hook_warn "$(pnix_hook_msg hook.desktop.refresh_failed \
        'Cannot refresh the desktop database for %s.' "$WPS_DESKTOP_USER_DIR")"
      break
    fi
  done
  return 0
}

# Install all per-app desktop entries.
wps_apply_desktop() {
  local rc=0 app
  for app in $WPS_DESKTOP_APPS; do
    wps_desktop_install "$app" || rc=1
  done
  wps_desktop_refresh
  return "$rc"
}

# Remove all per-app desktop entries.
wps_revert_desktop() {
  local rc=0 app
  for app in $WPS_DESKTOP_APPS; do
    wps_desktop_remove "$app" || rc=1
  done
  wps_desktop_refresh
  return "$rc"
}

# Disable the WPS cloud service: remove the execute bit and kill the process.
wps_cloud_disable() {
  if [ ! -f "$WPS_CLOUD_SVR" ]; then
    pnix_hook_warn "$(pnix_hook_msg hook.cloud.missing \
      '%s not found; skipping the cloud service change.' "$WPS_CLOUD_SVR")"
    return 0
  fi
  if ! wps_as_root chmod -x "$WPS_CLOUD_SVR"; then
    pnix_hook_err "$(pnix_hook_msg hook.cloud.chmod_failed \
      'Cannot remove execute permission from %s.' "$WPS_CLOUD_SVR")"
    return 1
  fi
  if ! mkdir -p "$(dirname "$WPS_CLOUD_MARKER")" || ! : > "$WPS_CLOUD_MARKER"; then
    wps_as_root chmod +x "$WPS_CLOUD_SVR" || true
    pnix_hook_err "$(pnix_hook_msg hook.cloud.marker_failed \
      'Cannot write %s.' "$WPS_CLOUD_MARKER")"
    return 1
  fi
  pkill -x wpscloudsvr 2> /dev/null || true
  pnix_hook_ok "$(pnix_hook_msg hook.cloud.disabled \
    'Disabled the WPS cloud service (removed execute permission and killed the process).')"
}

# Restore the cloud service execute bit when pnix disabled it.
wps_cloud_restore() {
  [ -e "$WPS_CLOUD_MARKER" ] || return 0
  if [ ! -f "$WPS_CLOUD_SVR" ]; then
    rm -f "$WPS_CLOUD_MARKER"
    pnix_hook_warn "$(pnix_hook_msg hook.cloud.missing \
      '%s not found; skipping the cloud service change.' "$WPS_CLOUD_SVR")"
    return 0
  fi
  if ! wps_as_root chmod +x "$WPS_CLOUD_SVR"; then
    pnix_hook_err "$(pnix_hook_msg hook.cloud.restore_failed \
      'Cannot restore execute permission for %s.' "$WPS_CLOUD_SVR")"
    return 1
  fi
  rm -f "$WPS_CLOUD_MARKER"
  pnix_hook_ok "$(pnix_hook_msg hook.cloud.restored \
    'Restored execute permission for the WPS cloud service.')"
}

# Keep a previous disable choice, otherwise ask (honoring -y / --assume-no).
wps_apply_cloud() {
  if [ -e "$WPS_CLOUD_MARKER" ]; then
    wps_cloud_disable
    return
  fi
  if pnix_hook_confirm --default no --prompt "$(pnix_hook_msg hook.cloud.prompt \
    'Disable the WPS cloud service?')"; then
    wps_cloud_disable
  else
    pnix_hook_info "$(pnix_hook_msg hook.cloud.kept \
      'Kept the WPS cloud service.')"
  fi
}

# Restore the original WPS libfreetype, or remove the pinned one.
wps_revert_freetype() {
  local rc=0
  if [ -e "$WPS_FREETYPE_BAK" ]; then
    if ! wps_as_root cp -Lf "$WPS_FREETYPE_BAK" "$WPS_FREETYPE"; then
      pnix_hook_err "$(pnix_hook_msg hook.file.restore_failed \
        'Cannot restore %s from %s.' "$WPS_FREETYPE" "$WPS_FREETYPE_BAK")"
      rc=1
    else
      wps_as_root chmod 644 "$WPS_FREETYPE" || true
      wps_as_root rm -f "$WPS_FREETYPE_BAK" || true
      pnix_hook_info "$(pnix_hook_msg hook.freetype.restored \
        'Restored the original WPS libfreetype.')"
    fi
  elif wps_freetype_is_fixed "$WPS_FREETYPE"; then
    wps_as_root rm -f "$WPS_FREETYPE" || rc=1
    pnix_hook_info "$(pnix_hook_msg hook.freetype.removed \
      'Removed the pinned libfreetype; WPS uses the system one again.')"
  fi
  return "$rc"
}

# Remove the missing WPS 19 font directory and refresh the font cache.
wps_revert_fonts() {
  local rc=0
  if [ -d "$WPS_FONT_DIR" ]; then
    if wps_as_root rm -rf "$WPS_FONT_DIR"; then
      pnix_hook_info "$(pnix_hook_msg hook.fonts.removed \
        'Removed %s.' "$WPS_FONT_DIR")"
      wps_as_root fc-cache -f "$WPS_FONT_BASE_DIR" || true
    else
      pnix_hook_err "$(pnix_hook_msg hook.file.remove_failed \
        'Cannot remove %s.' "$WPS_FONT_DIR")"
      rc=1
    fi
  fi
  return "$rc"
}

post_install() {
  local rc=0
  wps_clean_leftovers
  wps_apply_freetype || rc=1
  wps_apply_fonts || rc=1
  wps_mime_install || rc=1
  wps_apply_desktop || rc=1
  wps_apply_cloud || rc=1
  return "$rc"
}

post_upgrade() {
  local rc=0
  wps_clean_leftovers
  wps_apply_freetype || rc=1
  wps_apply_fonts || rc=1
  wps_mime_install || rc=1
  wps_apply_desktop || rc=1
  wps_apply_cloud || rc=1
  return "$rc"
}

post_remove() {
  local rc=0
  wps_clean_leftovers
  wps_revert_freetype || rc=1
  wps_revert_fonts || rc=1
  wps_mime_remove || rc=1
  wps_revert_desktop || rc=1
  wps_cloud_restore || rc=1
  return "$rc"
}

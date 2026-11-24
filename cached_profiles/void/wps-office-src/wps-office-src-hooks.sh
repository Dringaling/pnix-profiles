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
#   post_install() gồm ba phần fix cho WPS Office:
#   1. Gói wps-office KHÔNG đóng gói libfreetype riêng; Qt của WPS có RPATH
#      $ORIGIN nên nó lấy libfreetype của hệ thống và render font sai. Hook
#      đặt libfreetype 2.13.0 (libfreetype.so.6.19.0) ngay cạnh binary trong
#      /opt/kingsoft/wps-office/office6 để WPS nạp bản này; file tải từ kho
#      lưu trữ Arch Linux và được kiểm SHA256. Nếu ở đó đã có file lạ, hook
#      giữ nó ở libfreetype.so.6.pnix-bak. Đồng thời dọn rác của lần sửa
#      tay trước đó.
#   2. Cài các font còn thiếu của WPS 19 (kho iykrichie/wps-office-19-missing-
#      fonts-on-Linux) vào /usr/local/share/fonts/wps-19-missing rồi chạy
#      fc-cache.
#   3. WPS tự ghi ~/.local/share/mime/packages/Override.xml, khai báo
#      application/wps-office.* cho cùng đuôi file Office với weight 100, đè
#      lên type chuẩn (weight 50). Hệ quả: xdg-mime/browser gửi sai
#      Content-Type khi upload (Google Drive không nhận ra .docx/.xlsx...).
#      Hook ghi thêm override-wps.xml khai báo lại type chuẩn ở weight 100;
#      shared-mime-info xếp type cùng weight theo tên, nên
#      application/vnd.*/application/msword/application/rtf thắng mà không
#      cần sửa file của WPS. Sau đó chạy update-mime-database.
#   post_remove() gỡ file hook đã thêm (hoặc khôi phục bản .pnix-bak) và gỡ
#   thư mục font đã cài, đồng thời gỡ override MIME.
#
#   The wps-office packge does NOT ship its own libfreetype; WPS's Qt has
#   RPATH $ORIGIN, so it loads the system libfreetype and renders fonts
#   incorrectly. post_install() puts libfreetype 2.13.0
#   (libfreetype.so.6.19.0) next to the WPS binaries in
#   /opt/kingsoft/wps-office/office6 so WPS loads that build; the file is
#   downloaded from the Arch Linux archive and verified with SHA256. A foreign
#   file already there is kept as libfreetype.so.6.pnix-bak. Leftovers of the
#   previous manual fix are removed.
#   It also installs the missing WPS 19 fonts (repository
#   iykrichie/wps-office-19-missing-fonts-on-Linux) into
#   /usr/local/share/fonts/wps-19-missing and runs fc-cache.
#   WPS also writes ~/.local/share/mime/packages/Override.xml, claiming the
#   Office extensions as application/wps-office.* at weight 100 and hiding the
#   standard types (weight 50). That makes xdg-mime/browsers send a wrong
#   Content-Type on upload (Google Drive no longer recognises .docx/.xlsx...).
#   The hook writes override-wps.xml redeclaring the standard types at weight
#   100; shared-mime-info sorts equal weights by type name, so
#   application/vnd.*/application/msword/application/rtf win without touching
#   WPS's file. It then runs update-mime-database.
#   post_remove() removes the file added by the hook (or restores .pnix-bak),
#   the font directory it installed, and the MIME override.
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
WPS_MIME_MARKER="managed by pnix profile wps-office-src"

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
  rm -f /tmp/libfreetype-*.pkg.tar.zst /tmp/freetype2-*.pkg.tar.zst 2> /dev/null || true
  rm -f /tmp/usr/lib/libfreetype.so /tmp/usr/lib/libfreetype.so.6* 2> /dev/null || true
  rmdir /tmp/usr/lib /tmp/usr 2> /dev/null || true
  rm -rf /tmp/wps-office-19-missing-fonts-on-Linux 2> /dev/null || true
  if [ -n "${HOME:-}" ] && [ -d "${HOME}/.local/lib/wps-compat" ]; then
    rm -rf "${HOME}/.local/lib/wps-compat"
    echo "[wps-office-src] Removed ${HOME}/.local/lib/wps-compat (LD_PRELOAD workaround)."
  fi
}

# Fetch libfreetype into <dir> and print the extracted library path.
wps_fetch_freetype() {
  local dir="$1" pkg="$1/freetype2.pkg.tar.zst"
  if ! curl -fsSL -o "$pkg" "$WPS_FREETYPE_URL"; then
    echo "[wps-office-src] Cannot download $WPS_FREETYPE_URL." >&2
    return 1
  fi
  if ! tar -I zstd -xf "$pkg" -C "$dir" "$WPS_FREETYPE_MEMBER"; then
    echo "[wps-office-src] $WPS_FREETYPE_MEMBER is missing from the downloaded package." >&2
    return 1
  fi
  printf '%s\n' "${dir}/${WPS_FREETYPE_MEMBER}"
}

# Pin libfreetype next to the WPS binaries (see the header comment).
wps_install_freetype() {
  local src="${WPS_FREETYPE_SRC:-}" tmpdir=""

  if [ ! -d "$WPS_OFFICE_DIR" ]; then
    echo "[wps-office-src] $WPS_OFFICE_DIR not found; is wps-office installed? Skipping the libfreetype fix." >&2
    return 0
  fi

  if wps_freetype_is_fixed "$WPS_FREETYPE"; then
    echo "[wps-office-src] libfreetype already pinned; nothing to do."
    return 0
  fi

  if [ -z "$src" ]; then
    if ! command -v curl > /dev/null 2>&1 || ! command -v zstd > /dev/null 2>&1; then
      echo "[wps-office-src] curl and zstd are required to fetch libfreetype." >&2
      return 1
    fi
    tmpdir="$(mktemp -d "${TMPDIR:-/tmp}/pnix-wps-freetype-XXXXXX")" || return 1
    if ! src="$(wps_fetch_freetype "$tmpdir")"; then
      rm -rf "$tmpdir"
      return 1
    fi
  fi

  if ! wps_freetype_is_fixed "$src"; then
    echo "[wps-office-src] Unexpected SHA256 for $src; refusing to install it." >&2
    [ -n "$tmpdir" ] && rm -rf "$tmpdir"
    return 1
  fi

  # The package ships no libfreetype, so normally there is nothing to back up;
  # keep a foreign file (if any) so post_remove() can put it back.
  if [ -e "$WPS_FREETYPE" ] && [ ! -e "$WPS_FREETYPE_BAK" ]; then
    if ! wps_as_root cp -a "$WPS_FREETYPE" "$WPS_FREETYPE_BAK"; then
      echo "[wps-office-src] Cannot back up $WPS_FREETYPE." >&2
      [ -n "$tmpdir" ] && rm -rf "$tmpdir"
      return 1
    fi
  fi

  if ! wps_as_root cp -Lf "$src" "$WPS_FREETYPE" || ! wps_as_root chmod 644 "$WPS_FREETYPE"; then
    echo "[wps-office-src] Cannot install $src into $WPS_FREETYPE." >&2
    [ -n "$tmpdir" ] && rm -rf "$tmpdir"
    return 1
  fi

  [ -n "$tmpdir" ] && rm -rf "$tmpdir"
  echo "[wps-office-src] Installed libfreetype 2.13.0 (libfreetype.so.6.19.0) into $WPS_FREETYPE."
}

# Install the missing WPS 19 fonts and refresh the font cache.
wps_install_fonts() {
  local tmpdir="/tmp/wps-office-19-missing-fonts-on-Linux"
  local -a fonts=()

  if ! command -v git > /dev/null 2>&1; then
    echo "[wps-office-src] git is required to fetch the missing WPS fonts." >&2
    return 1
  fi
  if ! command -v fc-cache > /dev/null 2>&1; then
    echo "[wps-office-src] fc-cache not found; install fontconfig to register the fonts." >&2
    return 1
  fi

  rm -rf "$tmpdir"
  if ! git clone --depth 1 "$WPS_FONTS_REPO" "$tmpdir"; then
    rm -rf "$tmpdir"
    echo "[wps-office-src] Cannot clone $WPS_FONTS_REPO." >&2
    return 1
  fi

  mapfile -t fonts < <(find "$tmpdir" -maxdepth 1 -type f \( -iname "*.ttf" -o -iname "*.otf" \))
  if [ "${#fonts[@]}" -eq 0 ]; then
    rm -rf "$tmpdir"
    echo "[wps-office-src] No .ttf/.otf font files found in $WPS_FONTS_REPO." >&2
    return 1
  fi

  if ! wps_as_root mkdir -p "$WPS_FONT_DIR" || ! wps_as_root cp -f "${fonts[@]}" "${WPS_FONT_DIR}/"; then
    rm -rf "$tmpdir"
    echo "[wps-office-src] Cannot install the fonts into $WPS_FONT_DIR." >&2
    return 1
  fi
  rm -rf "$tmpdir"

  wps_as_root chmod 755 "$WPS_FONT_DIR" || true
  wps_as_root chmod 644 "${WPS_FONT_DIR}"/* 2> /dev/null || true
  if ! wps_as_root fc-cache -f "$WPS_FONT_BASE_DIR"; then
    echo "[wps-office-src] fc-cache failed; run it manually: fc-cache -f $WPS_FONT_BASE_DIR" >&2
  fi
  echo "[wps-office-src] Installed ${#fonts[@]} missing font(s) into $WPS_FONT_DIR."
}

# Ask before replacing a file pnix does not own. Enter/non-interactive = no
# (the safe default: keep a backup).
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
    echo "[wps-office-src] update-mime-database not found; install shared-mime-info." >&2
    return 1
  fi
  if ! update-mime-database "$WPS_MIME_BASE"; then
    echo "[wps-office-src] update-mime-database failed for $WPS_MIME_BASE." >&2
    return 1
  fi
  return 0
}

# Install the standard MIME override next to WPS's Override.xml.
wps_mime_install() {
  if [ -z "${XDG_DATA_HOME:-}" ] && [ -z "${HOME:-}" ]; then
    echo "[wps-office-src] Neither XDG_DATA_HOME nor HOME is set; cannot install the MIME override." >&2
    return 1
  fi

  if ! mkdir -p "$WPS_MIME_PKG_DIR"; then
    echo "[wps-office-src] Cannot create $WPS_MIME_PKG_DIR." >&2
    return 1
  fi

  if [ -e "$WPS_MIME_FILE" ] && ! grep -qF "$WPS_MIME_MARKER" "$WPS_MIME_FILE"; then
    echo "[wps-office-src] $WPS_MIME_FILE exists and is not managed by pnix:"
    sed 's/^/    /' "$WPS_MIME_FILE"
    if wps_confirm "Overwrite it without a backup?"; then
      rm -f "$WPS_MIME_BAK"
      echo "[wps-office-src] Overwriting $WPS_MIME_FILE without a backup."
    elif ! mv -f "$WPS_MIME_FILE" "$WPS_MIME_BAK"; then
      echo "[wps-office-src] Cannot back up $WPS_MIME_FILE." >&2
      return 1
    else
      echo "[wps-office-src] Backed up the existing file to $WPS_MIME_BAK."
    fi
  fi

  if wps_mime_content_matches; then
    echo "[wps-office-src] MIME override already up to date."
  else
    if ! wps_mime_xml > "$WPS_MIME_FILE"; then
      echo "[wps-office-src] Cannot write $WPS_MIME_FILE." >&2
      return 1
    fi
    chmod 644 "$WPS_MIME_FILE" 2> /dev/null || true
    echo "[wps-office-src] Wrote the MIME override to $WPS_MIME_FILE."
  fi

  wps_mime_refresh || return 1
}

# Remove the MIME override, restoring a foreign file saved by the install.
wps_mime_remove() {
  local rc=0

  if [ -e "$WPS_MIME_BAK" ]; then
    if ! mv -f "$WPS_MIME_BAK" "$WPS_MIME_FILE"; then
      echo "[wps-office-src] Cannot restore $WPS_MIME_FILE from $WPS_MIME_BAK." >&2
      rc=1
    else
      echo "[wps-office-src] Restored the previous $WPS_MIME_FILE."
    fi
  elif [ -e "$WPS_MIME_FILE" ] && grep -qF "$WPS_MIME_MARKER" "$WPS_MIME_FILE"; then
    if ! rm -f "$WPS_MIME_FILE"; then
      echo "[wps-office-src] Cannot remove $WPS_MIME_FILE." >&2
      rc=1
    else
      echo "[wps-office-src] Removed $WPS_MIME_FILE."
    fi
  fi

  if [ -d "$WPS_MIME_BASE" ]; then
    wps_mime_refresh || rc=1
  fi
  return "$rc"
}

post_install() {
  local rc=0
  wps_clean_leftovers
  wps_install_freetype || rc=1
  wps_install_fonts || rc=1
  wps_mime_install || rc=1
  return "$rc"
}

post_remove() {
  local rc=0

  if [ -e "$WPS_FREETYPE_BAK" ]; then
    if ! wps_as_root cp -Lf "$WPS_FREETYPE_BAK" "$WPS_FREETYPE"; then
      echo "[wps-office-src] Cannot restore $WPS_FREETYPE from $WPS_FREETYPE_BAK." >&2
      rc=1
    else
      wps_as_root chmod 644 "$WPS_FREETYPE" || true
      wps_as_root rm -f "$WPS_FREETYPE_BAK" || true
      echo "[wps-office-src] Restored the original WPS libfreetype."
    fi
  elif wps_freetype_is_fixed "$WPS_FREETYPE"; then
    wps_as_root rm -f "$WPS_FREETYPE" || rc=1
    echo "[wps-office-src] Removed the pinned libfreetype; WPS uses the system one again."
  fi

  if [ -d "$WPS_FONT_DIR" ]; then
    if wps_as_root rm -rf "$WPS_FONT_DIR"; then
      echo "[wps-office-src] Removed $WPS_FONT_DIR."
      wps_as_root fc-cache -f "$WPS_FONT_BASE_DIR" || true
    else
      echo "[wps-office-src] Cannot remove $WPS_FONT_DIR." >&2
      rc=1
    fi
  fi

  wps_mime_remove || rc=1

  return "$rc"
}

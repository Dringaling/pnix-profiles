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
#   post_install() gồm hai phần fix font của WPS Office:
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
#   post_remove() gỡ file hook đã thêm (hoặc khôi phục bản .pnix-bak) và gỡ
#   thư mục font đã cài.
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
#   post_remove() removes the file added by the hook (or restores .pnix-bak)
#   and the font directory it installed.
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

post_install() {
  local rc=0
  wps_clean_leftovers
  wps_install_freetype || rc=1
  wps_install_fonts || rc=1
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

  return "$rc"
}

# shellcheck shell=bash
# QA & pnix-doctor contract for profile: sys-utilities (void/xbps)

VERIFY_BINS="chronyc fastfetch micro curl wget"
VERIFY_SERVICES="chronyd"
VERIFY_ENV=""
QA_NEEDS_REBOOT=1
QA_NEEDS_GUI=0
QA_SCENARIOS="default"

verify() {
  if fastfetch --version > /dev/null 2>&1; then
    pnix_check_pass "sys.fastfetch" "$(fastfetch --version 2> /dev/null | head -n1)"
  else
    pnix_check_fail "sys.fastfetch" "fastfetch --version failed" "Run: pnix-install -f sys-utilities"
  fi
  if [ -L "/var/service/zramen" ] || [ -d "/var/service/zramen" ]; then
    pnix_check_pass "sys.zramen_enabled" "/var/service/zramen symlink is present"
  else
    pnix_check_fail "sys.zramen_enabled" "/var/service/zramen is not enabled" "sudo ln -s /etc/sv/zramen /var/service/"
  fi
}
